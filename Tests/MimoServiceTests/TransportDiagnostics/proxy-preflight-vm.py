#!/usr/bin/env python3
"""Installed 3.2 admission tests; root on mimo-vm only. No secrets leave the VM.

Usage: sudo python3 proxy-preflight-vm.py OWNER_ONLY_DIRECTORY admission|recovery
Stage the current release_v21_controls helper plus baseline-state.json and a
private state.plist backup there first. Final restoration is a separate recorded
step so failed evidence is not erased by automatic retries.
"""
import concurrent.futures,datetime,fcntl,hashlib,json,os,pathlib,plistlib,socket,subprocess,sys,threading,time

P=pathlib.Path;os.umask(0o077)
assert os.geteuid()==0 and 'B7E215A5-5447-584C-98F9-809346832111' in subprocess.check_output(['/usr/sbin/ioreg','-rd1','-c','IOPlatformExpertDevice'],text=True)
root=P(sys.argv[1]);assert root.is_dir() and root.stat().st_uid==0 and root.stat().st_mode&0o077==0
support=P('/Library/Application Support/Mimo');anchor='com.apple/000.mimo'
def save(name,value):(root/name).write_text(json.dumps(value,indent=2)+'\n')
def call(command=None,**fields):
 args=[str(root/'controls')]
 if command:
  q=root/('request-'+str(time.time_ns())+'.json');q.write_text(json.dumps(dict(command=command,protocolVersion=8,**fields)));args+=['request',str(q)]
 try:
  p=subprocess.run(args,capture_output=True,text=True,timeout=80)
  assert p.returncode==0,'RPC process failed'
  return json.loads(p.stdout)
 finally:
  if command:q.unlink(missing_ok=True)
def checked(command,**fields):
 r=call(command,**fields);assert not r.get('failure'),r.get('failure');return r
def state():return call()['state']
def wait(predicate,seconds=60):
 end=time.monotonic()+seconds
 while time.monotonic()<end:
  s=state()
  if predicate(s):return s
  time.sleep(.3)
 raise AssertionError('terminal state deadline')
def active(mode):return wait(lambda s:s['routing']['phase']=='active' and s['routing'].get('effectiveMode')==mode)
def route(mode,family=None):
 if family:
  c=state()['routing']['configuration'];c['mode']=mode;c['networkFamily']=family;checked('configureRouting',routing=c)
 else:checked('configureRouting',requestedMode=mode)
 return active(mode)
def events(since):
 rows=[]
 for p in P('/Library/Logs/Mimo').glob('runtime-*.jsonl'):
  if p.stat().st_mtime<since:continue
  for line in p.read_text(errors='replace').splitlines():
   try:
    row=json.loads(line);stamp=datetime.datetime.fromisoformat(row['timestamp'].replace('Z','+00:00')).timestamp()
    if stamp>=since:rows.append(row)
   except (ValueError,KeyError):pass
 return sorted(rows,key=lambda x:x['timestamp'])
def pf():
 # Read rules and receipt under the same mutation lock. Otherwise a legitimate
 # native-policy refresh can publish between pfctl and the expected-file read.
 with (support/'Runtime/pf-mutation.lock').open('a') as lock:
  deadline=time.monotonic()+5
  while True:
   try:fcntl.flock(lock,fcntl.LOCK_SH|fcntl.LOCK_NB);break
   except BlockingIOError:
    assert time.monotonic()<deadline,'firewall snapshot lock deadline';time.sleep(.01)
  rules=subprocess.check_output(['/sbin/pfctl','-a',anchor,'-sr'],stderr=subprocess.DEVNULL,text=True)
  return {'rules':rules,'expected_matches':rules==(support/'Runtime/guard.expected').read_text(),
          'gate':(support/'Runtime/gate.state').read_text(),'epoch':(support/'Runtime/pf-mutation.epoch').read_text()}
def local_config():
 d=plistlib.loads((support/'Service/state.plist').read_bytes())
 return {k:d.get(k) for k in ['service.routing','service.local-proxy-passwords','service.revision']}
def receive(c,count):
 data=b''
 while len(data)<count:
  v=c.recv(count-len(data))
  if not v:raise EOFError()
  data+=v
 return data
class Fixture:
 def __init__(self,behavior):
  self.behavior=behavior;self.stop=threading.Event();self.entered=threading.Event();self.calls=0;self.stages=[]
  self.server=socket.socket();self.server.bind(('127.0.0.1',0));self.port=self.server.getsockname()[1];self.server.listen();self.server.settimeout(.2)
  self.thread=threading.Thread(target=self.serve,daemon=True);self.thread.start()
 def serve(self):
  while not self.stop.is_set():
   try:c,_=self.server.accept()
   except socket.timeout:continue
   except OSError:break
   self.calls+=1;number=self.calls
   threading.Thread(target=self.connection,args=(c,number),daemon=True).start()
 def connection(self,c,number):
  with c:
   c.settimeout(8);self.entered.set()
   try:
    if self.behavior=='stall':self.stop.wait(7);return
    if self.behavior=='closed':return
    if self.behavior=='http407':
     data=b''
     while b'\r\n\r\n' not in data and len(data)<8192:data+=c.recv(1024)
     self.stages.append('http407');c.sendall(b'HTTP/1.1 407 Proxy Authentication Required\r\nContent-Length: 0\r\n\r\n');return
    version,count=receive(c,2);assert version==5;methods=receive(c,count);method=2 if 2 in methods else 0;c.sendall(bytes([5,method]))
    if method==2:
     version,count=receive(c,2);assert version==1;receive(c,count);receive(c,receive(c,1)[0])
     denied=self.behavior=='auth' or (self.behavior=='later-auth' and number>1)
     c.sendall(bytes([1,int(denied)]));self.stages.append('auth-rejected' if denied else 'auth-accepted')
     if denied:return
    version,command,_,kind=receive(c,4);assert version==5 and command==1
    size={1:4,4:16}.get(kind);size=receive(c,1)[0] if kind==3 else size;receive(c,size);receive(c,2)
    reply=5 if self.behavior=='reply5' else 0;self.stages.append('connect-'+str(reply));c.sendall(bytes([5,reply,0,1,127,0,0,1,0,80]))
   except (OSError,EOFError,AssertionError):pass
 def close(self):self.stop.set();self.server.close();self.thread.join(timeout=2)
def add(name,port,kind='socks5'):
 checked('saveProxy',proxy={'name':name,'type':kind,'server':'127.0.0.1','port':port,'username':'fixture-user'},proxyPassword='fixture-password')
 return next(e['id'] for e in state()['routing']['configuration']['proxies'] if e['proxy']['name']==name)
def reject(label,behavior,error):
 fixture=Fixture(behavior);id=None
 try:
  id=add('V32 '+label,fixture.port,'http' if behavior=='http407' else 'socks5')
  before=local_config();access=state()['routing'];prior=pf();start=time.time()
  result=call('selectProxy',proxyID=id);duration=time.time()-start;after=state();rows=events(start);physical=pf()
  save(label+'-events.private.json',rows);save(label+'-reply.private.json',result)
  assert result.get('failure')==error,(label,result.get('failure'))
  assert local_config()==before,'rejected selection mutated stored settings'
  assert physical['rules']==prior['rules'] and physical['expected_matches'],'rejected selection changed PF'
  assert after['routing']['configuration']==access['configuration'] and after['routing']['phase']==access['phase']
  forbidden={'lookup_started','mimo_gate_closed','mimo_final_profile_loaded','mimo_routing_configuration_committed','mimo_native_policy_failed'}
  assert not [r for r in rows if r['event'] in forbidden], 'rejected candidate caused routing/provider activity'
  assert duration<12,'preflight exceeded bound'
  return {'case':label,'passed':True,'failure':error,'seconds':round(duration,3),'stages':fixture.stages,'unchanged_configuration':True,'unchanged_firewall':True}
 finally:
  fixture.close()
  if id:checked('removeProxy',proxyID=id)
def settle(label,mode,seconds=36):
 start=time.time();samples=[]
 while time.time()-start<seconds:
  s=state();physical=pf();assert s['routing']['phase']=='active' and s['routing'].get('effectiveMode')==mode
  assert physical['expected_matches'];samples.append({'time':time.time(),'phase':s['routing']['phase'],'gate':physical['gate']});time.sleep(2)
 rows=events(start);save(label+'-events.private.json',rows)
 bad=[r for r in rows if r['level']=='error' or r['event'] in {'lookup_started','mimo_gate_closed','mimo_peer_repair_started'}]
 assert not bad,'unexpected settled activity'
 return {'seconds':round(time.time()-start,1),'samples':len(samples),'unexpected_events':0}
def admission():
 results=[];s=state();mode=s['routing']['configuration']['mode'];assert s['routing']['phase']=='active'
 for label,behavior,error in [('socks-auth','auth','proxyAuthentication'),('http-auth','http407','proxyAuthentication'),('connect-reply','reply5','proxyTunnelRejected'),('closed','closed','proxyClosed'),('timeout','stall','proxyTimeout')]:
  results.append(reject(label,behavior,error));save('admission-summary.json',results)
 # macOS may suppress the reset for a closed port. Accept the actual socket
 # outcome, never mislabel a timeout as a refusal.
 f=socket.socket();f.bind(('127.0.0.1',0));port=f.getsockname()[1];id=add('V32 refused',port)
 try:
  before=local_config();reply=call('selectProxy',proxyID=id);assert reply.get('failure') in ('proxyRefused','proxyTimeout');assert local_config()==before
  results.append({'case':'closed-port','passed':True,'failure':reply['failure']})
 finally:f.close();checked('removeProxy',proxyID=id)
 results.append({'case':'settled-approved','passed':True,**settle('admission-settled',mode)})
 save('admission-summary.json',results);print(json.dumps(results),flush=True)
def rapid():
 fixture=Fixture('stall');id=add('V32 cancel',fixture.port)
 try:
  original=state()['routing']['configuration']['activeProxyID'];start=time.time()
  with concurrent.futures.ThreadPoolExecutor(max_workers=1) as pool:
   pending=pool.submit(call,'selectProxy',proxyID=id);assert fixture.entered.wait(5)
   direct=checked('configureRouting',requestedMode='direct');response=pending.result(timeout=15)
  assert response.get('controlOutcome')=='cancelled' and not response.get('failure')
  s=active('direct');assert s['routing']['configuration']['activeProxyID']==original
  evidence={'passed':True,'seconds':round(time.time()-start,3),'outcome':'cancelled','selection_retained':True,**settle('rapid-direct','direct')}
  save('rapid-summary.json',evidence);print(json.dumps(evidence),flush=True)
 finally:fixture.close();checked('removeProxy',proxyID=id)
def recovery():
 fixture=Fixture('later-auth');id=add('V32 after admission',fixture.port);original=state()['routing']['configuration']['activeProxyID'];start=time.time()
 try:
  checked('selectProxy',proxyID=id)
  wait(lambda s:s['routing']['phase']=='blocked' and ('coolingDown' in s['status'] or 'providerPaused' in s['status']),70)
  # Wait until provider rotation has finished; this is a settled-failure audit.
  end=time.monotonic()+70
  while time.monotonic()<end:
   s=state()
   if 'coolingDown' in s['status']:break
   time.sleep(1)
  assert 'coolingDown' in state()['status'],'not yet settled'
  settled=time.time();samples=[]
  while time.time()-settled<36:
   s=state();p=pf();save('failure-latest-sample.private.json',{'state':s,'physical':p});assert s['routing']['phase']=='blocked' and p['expected_matches']
   assert 'mimo:probe:proxy' not in p['rules'] and 'mimo:transition:deny' in p['rules'],'stale probe grant retained'
   samples.append({'phase':'blocked','gate':p['gate'],'epoch':p['epoch']});time.sleep(2)
  rows=events(settled);save('failure-settled-events.private.json',rows)
  assert not [r for r in rows if r['event'] in {'lookup_started','mimo_gate_closed','mimo_native_policy_failed','mimo_blocked_native_transport_failed'}], 'failure loop'
  switched=checked('selectProxy',proxyID=original);assert switched['state']['routing']['configuration']['activeProxyID']==original
  checked('testProvider',provider='ipWhois');active(state()['routing']['configuration']['mode'])
  result={'passed':True,'settled_seconds':round(time.time()-settled,1),'samples':len(samples),'probe_permission_removed':True,'retry_from_blocked':True,'preflight_stages':fixture.stages}
  save('recovery-summary.json',result);print(json.dumps(result),flush=True)
 finally:
  fixture.close()
  if state()['routing']['configuration']['activeProxyID']==id:
   checked('configureRouting',requestedMode='direct');checked('selectProxy',proxyID=original)
  checked('removeProxy',proxyID=id)
def matrix():
 results=[]
 for mode,family in [('global','ipv4'),('rule','dual'),('global','dual')]:
  route(mode,family)
  label=mode+'-'+family+'-authentication'
  evidence=reject(label,'auth','proxyAuthentication')
  evidence.update(mode=mode,family=family,settled=settle(label,mode))
  results.append(evidence);save('matrix-summary.json',results)
 route('rule','ipv4')
 results.append({'case':'protected-recovery-after-rapid-Direct','passed':True,**settle('matrix-restored-rule','rule')})
 save('matrix-summary.json',results);print(json.dumps(results),flush=True)
if sys.argv[2]=='admission':admission()
elif sys.argv[2]=='rapid':rapid()
elif sys.argv[2]=='recovery':recovery()

elif sys.argv[2]=='matrix':matrix()
