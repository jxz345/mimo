#!/usr/bin/env python3
"""Bounded, fragmented controller-stream fixture. No host network settings or Mimo services are touched."""
import argparse, json, pathlib, socket, subprocess, tempfile, threading
ROOT = pathlib.Path(__file__).resolve().parents[3]
p = argparse.ArgumentParser(); p.add_argument('output', type=pathlib.Path); a = p.parse_args()
out = a.output.resolve(); assert out.is_relative_to(ROOT / '.build'); out.mkdir(exist_ok=True, parents=True)
sources = sorted((ROOT / 'Sources/MimoShared').glob('*.swift'))
sources += [ROOT / 'Sources/MimoService' / name for name in ['MimoLookupSession.swift', 'MimoEngineDiagnostics.swift']]
sources += [pathlib.Path(__file__).with_name('probe.swift')]
r = subprocess.run(['xcrun', 'swiftc', '-swift-version', '6', '-parse-as-library', *map(str, sources), '-o', str(out / 'probe')], capture_output=True, text=True)
(out / 'compile.log').write_text(r.stdout + r.stderr)
if r.returncode: raise SystemExit(r.stderr)
with tempfile.TemporaryDirectory(prefix='mimo-diag-') as temp:
    path = str(pathlib.Path(temp) / 'controller.sock')
    server = socket.socket(socket.AF_UNIX); server.bind(path); server.listen()
    def serve():
        conn, _ = server.accept()
        with conn:
            request = conn.recv(4096); assert b'HTTP/1.0' in request and b'/logs?level=warning' in request
            def warning(destination='ipwho.is:443'):
                return json.dumps({'type': 'warning', 'payload': f'[TCP] dial password-canary 127.0.0.1:1234 --> {destination} error: SOCKS error: 5 username-canary'}).encode() + b'\n'
            payload = b'HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n'
            payload += warning('private-canary.invalid:443') + b'x' * 40000 + b'\n' + warning() * 40
            for n in range(0, len(payload), 127): conn.sendall(payload[n:n+127])
    thread = threading.Thread(target=serve); thread.start()
    result = subprocess.run([str(out/'probe'), 'stream', path], capture_output=True, text=True, timeout=8)
    thread.join(timeout=2); server.close(); assert not thread.is_alive()
    assert result.returncode == 0, result.stderr
    data = json.loads(result.stdout); events = data['events']
    warnings = [e for e in events if e['event'] == 'mimo_probe_engine_warning']
    summary = next(e for e in events if e['event'] == 'mimo_probe_engine_summary')
    assert len(warnings) == 8 and summary['dropped'] == '32', data
    assert all(e['reason'] == 'socks_reply_5' for e in warnings)
    assert 'canary' not in result.stdout and 'private-canary.invalid' not in result.stdout
    assert any(e.get('state') == 'closed' for e in events)
    (out/'stream-result.json').write_text(json.dumps(data, indent=2)+'\n')
    # Missing controller cannot delay the caller or start a retry loop.
    result = subprocess.run([str(out/'probe'), 'stream', path+'.missing'], capture_output=True, text=True, timeout=8)
    data = json.loads(result.stdout)
    assert len([e for e in data['events'] if e['event']=='mimo_probe_engine_stream']) == 1
    assert not any(e['event']=='mimo_probe_engine_warning' for e in data['events'])
    (out/'missing-result.json').write_text(json.dumps(data, indent=2)+'\n')
print('PASS: fragmented/oversized stream, exact provider filter, 8-message cap, privacy, EOF cleanup and missing-controller isolation')
