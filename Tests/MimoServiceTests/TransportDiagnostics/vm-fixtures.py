#!/usr/bin/env python3
"""VM-only SOCKS rejection vs post-CONNECT TLS closure, using the unchanged installed engine.

No production profile, provider, firewall, DNS, trust or routing changes. All fixture
traffic is loopback. Synthetic proxy credentials must never appear in diagnostics.
"""
import hashlib, json, os, pathlib, socket, subprocess, sys, threading, time
assert subprocess.check_output(['/usr/sbin/sysctl', '-n', 'hw.model'], text=True).startswith('VirtualMac')
root = pathlib.Path(sys.argv[1]); assert root.is_dir() and root.stat().st_mode & 0o077 == 0
os.umask(0o077)
engine = pathlib.Path('/Library/Application Support/Mimo/Runtime/mihomo')
results = []
for case in ['socks-auth-rejected', 'socks-connect-reply', 'tls-closed']:
    folder = root / case; folder.mkdir(mode=0o700)
    server = socket.socket(); server.bind(('127.0.0.1', 0)); server.listen(); server.settimeout(.2)
    probe = socket.socket(); probe.bind(('127.0.0.1', 0)); port = probe.getsockname()[1]; probe.close()
    stop = threading.Event(); stages = []; workers = []
    def receive(conn, n):
        data = b''
        while len(data) < n:
            part = conn.recv(n-len(data))
            if not part: raise EOFError()
            data += part
        return data
    def connection(conn):
        with conn:
            conn.settimeout(5)
            try:
                v, count = receive(conn, 2); assert v == 5; receive(conn, count); conn.sendall(b'\x05\x02')
                v, count = receive(conn, 2); assert v == 1; receive(conn, count)
                count = receive(conn, 1)[0]; receive(conn, count)
                if case == 'socks-auth-rejected':
                    stages.append('socks_auth_rejected'); conn.sendall(b'\x01\x01'); return
                conn.sendall(b'\x01\x00')
                v, command, _, kind = receive(conn, 4); assert v == 5 and command == 1
                receive(conn, {1:4, 4:16}.get(kind, 0) if kind != 3 else receive(conn,1)[0]); receive(conn,2)
                stages.append('socks_connect')
                conn.sendall(bytes([5, 5 if case == 'socks-connect-reply' else 0, 0, 1, 127, 0, 0, 1, 0, 80]))
                if case == 'tls-closed':
                    assert receive(conn, 1) == b'\x16'; stages.append('client_hello_then_close')
            except (EOFError, OSError): pass
    def serve():
        while not stop.is_set():
            try: conn, _ = server.accept()
            except socket.timeout: continue
            except OSError: break
            worker = threading.Thread(target=connection, args=(conn,)); worker.start(); workers.append(worker)
    thread = threading.Thread(target=serve); thread.start()
    controller = folder / 'control.sock'
    config = {'mixed-port': port, 'allow-lan': False, 'bind-address': '127.0.0.1', 'mode': 'rule',
              'log-level': 'silent', 'external-controller-unix': str(controller), 'tun': {'enable': False},
              'proxies': [{'name': 'fixture-canary', 'type': 'socks5', 'server': '127.0.0.1',
                           'port': server.getsockname()[1], 'username': 'username-canary', 'password': 'password-canary'}],
              'rules': ['MATCH,fixture-canary']}
    profile = folder/'config.json'; profile.write_text(json.dumps(config))
    process = subprocess.Popen([str(engine), '-d', str(folder), '-f', str(profile)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        deadline = time.monotonic()+5
        while not controller.exists() and process.poll() is None and time.monotonic()<deadline: time.sleep(.05)
        assert controller.exists() and process.poll() is None, 'fixture engine failed to start'
        run = subprocess.run([str(root/'probe'), 'request', str(controller), str(port)], capture_output=True, text=True, timeout=22)
        assert run.returncode == 0, run.stderr
        report = json.loads(run.stdout); assert 'canary' not in run.stdout, 'diagnostic privacy failure'
        assert report['outcome'] == 'failed' and stages, report
        errors = [e for e in report['events'] if e['event']=='mimo_probe_transport_error']
        warnings = [e for e in report['events'] if e['event']=='mimo_probe_engine_warning']
        metrics = [e for e in report['events'] if e['event']=='mimo_probe_transport_metrics']
        assert errors and metrics, report
        assert errors[0]['domain']=='NSURLErrorDomain' and errors[0]['code']=='-1200', report
        if case == 'socks-auth-rejected': assert any(e['reason']=='proxy_authentication' for e in warnings), report
        elif case == 'tls-closed':
            assert 'client_hello_then_close' in stages and not warnings, report
            assert all(e['tls_completed']=='false' for e in metrics), report
        else:
            # Pinned mihomo reads but does not validate the SOCKS CONNECT REP byte.
            # Preserve this blind spot: no warning is NOT proof of upstream success.
            assert not warnings, report
            report['limitation'] = 'SOCKS CONNECT rejection is not emitted by the unchanged engine'
        report.update(case=case, passed=True, fixture_stages=stages)
        (root/(case+'-result.json')).write_text(json.dumps(report, indent=2)+'\n'); results.append(report)
    finally:
        process.terminate()
        try: process.wait(timeout=3)
        except subprocess.TimeoutExpired: process.kill(); process.wait()
        stop.set(); server.close(); thread.join(timeout=2)
        for worker in workers: worker.join(timeout=6)
        profile.unlink(missing_ok=True)
summary = {'passed': len(results), 'total': 3, 'engine_sha256': hashlib.sha256(engine.read_bytes()).hexdigest(), 'cases': results}
(root/'fixtures-result.json').write_text(json.dumps(summary, indent=2)+'\n')
print(json.dumps(summary))
