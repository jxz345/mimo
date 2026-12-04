#!/usr/bin/env python3
"""Read-only, inbound-only SOCKS reply trace. Never saves raw packets or secrets.

Requires sudo for tcpdump. Selects the saved proxy by name but does not change it.
Run before reproducing; only incoming packets from that proxy are inspected.
Outgoing usernames, passwords, CONNECT destinations and ClientHellos are excluded
by the capture filter. Prints numeric response codes, never packet contents.
"""
import argparse
import datetime
import ipaddress
import json
import os
import pathlib
import plistlib
import re
import selectors
import socket
import struct
import subprocess
import time


class Reply:
    def __init__(self, emit):
        self.emit = emit
        self.stage = 'method'
        self.data = bytearray()

    def feed(self, data):
        if self.stage == 'done':
            return
        self.data.extend(data)
        if len(self.data) > 4096:
            self.stage = 'done'
            return
        while True:
            if self.stage == 'method':
                if len(self.data) < 2:
                    return
                if self.data[0] != 5:
                    self.emit('not_at_socks_start', {})
                    self.stage = 'done'
                    return
                method = self.data[1]
                del self.data[:2]
                self.emit('socks_method', {'method': method})
                self.stage = 'auth' if method == 2 else 'connect' if method == 0 else 'done'
            elif self.stage == 'auth':
                if len(self.data) < 2:
                    return
                version, status = self.data[:2]
                del self.data[:2]
                self.emit('socks_auth', {'version': version, 'status': status})
                self.stage = 'connect' if version == 1 and status == 0 else 'done'
            elif self.stage == 'connect':
                if len(self.data) < 5:
                    return
                version, reply, reserved, kind = self.data[:4]
                length = {1: 10, 4: 22}.get(kind, 7 + self.data[4] if kind == 3 else 0)
                if not length:
                    self.emit('invalid_socks_address_type', {'type': kind})
                    self.stage = 'done'
                    return
                if len(self.data) < length:
                    return
                del self.data[:length]
                self.emit('socks_connect', {'version': version, 'reply': reply, 'reserved': reserved})
                self.stage = 'upstream' if version == 5 and reply == 0 else 'done'
            elif self.stage == 'upstream':
                if len(self.data) < 5:
                    return
                tls = self.data[0] in (20, 21, 22, 23) and self.data[1] == 3
                self.emit('first_upstream_record', {'looks_like_tls': tls,
                                                   'tls_record_type': self.data[0] if tls else None})
                self.data.clear()
                self.stage = 'done'
                return
            else:
                self.data.clear()
                return


def self_test():
    for reply in (0, 1, 2, 3, 4, 5, 6, 7, 8):
        output = []
        parser = Reply(lambda event, fields: output.append((event, fields)))
        wire = b'\x05\x02\x01\x00' + bytes([5, reply, 0, 1, 127, 0, 0, 1, 0, 80])
        for byte in wire:
            parser.feed(bytes([byte]))
        assert output[-1] == ('socks_connect', {'version': 5, 'reply': reply, 'reserved': 0})
    output = []
    parser = Reply(lambda event, fields: output.append((event, fields)))
    parser.feed(b'\x05\x00\x05\x00\x00\x03\x04test\x00\x50\x16\x03\x03\x00\x20')
    assert output[-1][0] == 'first_upstream_record'
    assert 'test' not in json.dumps(output)
    print('PASS: fragmented SOCKS replies 0–8; coalesced domain reply/TLS; no raw-address output.')


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('--proxy', default='IPRaft')
    args.add_argument('--seconds', type=int, default=90)
    args.add_argument('--interface', action='append')
    args.add_argument('--self-test', action='store_true')
    args = args.parse_args()
    if args.self_test:
        self_test()
        return
    if os.geteuid() != 0:
        raise SystemExit('Run with sudo; packet capture requires root. No settings are changed.')
    if not 1 <= args.seconds <= 300:
        raise SystemExit('Duration must be 1–300 seconds.')
    store = plistlib.loads(pathlib.Path('/Library/Application Support/Mimo/Service/state.plist').read_bytes())
    routing = json.loads(store['service.routing'])
    entries = [x['proxy'] for x in routing.get('proxies', [])
               if args.proxy.lower() in x['proxy']['name'].lower()]
    if len(entries) != 1 or entries[0]['type'] != 'socks5':
        raise SystemExit('Choose exactly one saved SOCKS5 proxy using --proxy NAME.')
    proxy = entries[0]
    try:
        address = ipaddress.ip_address(proxy['server'])
    except ValueError:
        raise SystemExit('This trace requires a saved numeric proxy address; no DNS query was made.')
    if address.version != 4:
        raise SystemExit('This diagnostic currently parses IPv4 proxy transport only.')
    interfaces = args.interface or [name for _, name in socket.if_nameindex() if re.fullmatch(r'en\d+', name)]
    if not interfaces or any(not re.fullmatch(r'en\d+', name) for name in interfaces):
        raise SystemExit('Select physical enN interfaces only.')
    processes, flows = [], {}
    selector = selectors.DefaultSelector()
    limit = 250

    def emit(interface, flow, event, fields):
        nonlocal limit
        if limit <= 0:
            return
        limit -= 1
        print(json.dumps(dict(time=datetime.datetime.now(datetime.timezone.utc).isoformat(),
                              interface=interface, flow=flow, event=event, **fields)), flush=True)

    def packet(interface, data):
        if len(data) < 40 or data[0] >> 4 != 4 or data[9] != 6:
            return
        offset = (data[0] & 15) * 4
        if offset < 20 or len(data) < offset + 20:
            return
        total = struct.unpack('!H', data[2:4])[0]
        source, dest, seq = struct.unpack('!HHI', data[offset:offset + 8])
        flags = data[offset + 13]
        header = (data[offset + 12] >> 4) * 4
        if header < 20:
            return
        key = (interface, dest)
        if key not in flows:
            if len(flows) >= 128:
                return
            ident = len(flows) + 1
            flows[key] = {'id': ident, 'next': None, 'pending': {},
                          'reply': Reply(lambda event, fields: emit(interface, ident, event, fields))}
        flow = flows[key]
        if flags & 2:
            flow['next'] = (seq + 1) & 0xffffffff
        payload = bytes(data[offset + header:min(total, len(data))])
        if payload:
            if flow['next'] is None:
                flow['next'] = seq
            if seq < flow['next']:
                payload = payload[flow['next'] - seq:]
                seq = flow['next']
            if payload and len(flow['pending']) < 8:
                flow['pending'][seq] = payload
            while flow['next'] in flow['pending']:
                chunk = flow['pending'].pop(flow['next'])
                flow['reply'].feed(chunk)
                flow['next'] += len(chunk)
        if flags & 5:
            emit(interface, flow['id'], 'server_closed', {'reset': bool(flags & 4),
                                                        'parser_stage': flow['reply'].stage})

    print('Read-only SOCKS reply trace. No raw capture file; outgoing credentials are excluded.', flush=True)
    try:
        for interface in interfaces:
            # -x excludes the link header; only incoming server packets match.
            command = ['/usr/sbin/tcpdump', '-i', interface, '-nn', '-l', '-s', '512', '-x',
                       'tcp', 'and', 'src', 'host', str(address), 'and', 'src', 'port', str(proxy['port'])]
            proc = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
            os.set_blocking(proc.stdout.fileno(), False)
            processes.append(proc)
            selector.register(proc.stdout, selectors.EVENT_READ,
                              {'interface': interface, 'text': b'', 'packet': bytearray()})
        print('READY: select IPRaft, reproduce once, then return to your usual proxy. Stops automatically.', flush=True)
        end = time.monotonic() + args.seconds
        while time.monotonic() < end and limit > 0:
            for key, _ in selector.select(timeout=.25):
                meta = key.data
                chunk = os.read(key.fileobj.fileno(), 65536)
                if not chunk:
                    selector.unregister(key.fileobj)
                    continue
                meta['text'] += chunk
                while b'\n' in meta['text']:
                    line, meta['text'] = meta['text'].split(b'\n', 1)
                    match = re.match(rb'\s*0x[0-9a-f]+:\s+([0-9a-f ]+)$', line)
                    if match:
                        if len(meta['packet']) < 1024:
                            meta['packet'].extend(bytes.fromhex(match[1].decode()))
                    elif meta['packet']:
                        packet(meta['interface'], meta['packet'])
                        meta['packet'].clear()
            if not selector.get_map():
                break
    except KeyboardInterrupt:
        pass
    finally:
        for key in list(selector.get_map().values()):
            if key.data['packet']:
                packet(key.data['interface'], key.data['packet'])
        for proc in processes:
            proc.terminate()
        for proc in processes:
            try:
                proc.wait(timeout=2)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()
        print('Finished. No Mimo, firewall, routing, DNS or trust settings were changed.', flush=True)


if __name__ == '__main__':
    main()
