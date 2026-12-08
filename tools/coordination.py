"""Cooperative coordination: fresh isolated clone per transaction, ordinary push, retry from remote."""
import argparse,json,subprocess,tempfile,uuid,datetime,pathlib

def git(root,*args):
 return subprocess.check_output(['git','-C',str(root),*args],stderr=subprocess.STDOUT,text=True).strip()
def overlap(a,b):
 a=a.replace('\\','/').strip('/').lower();b=b.replace('\\','/').strip('/').lower()
 if not a or not b or '..' in a.split('/')+b.split('/'): raise ValueError('Invalid path')
 return a==b or a.startswith(b+'/') or b.startswith(a+'/')
def apply(root,a):
 d=root/'docs/coordination'; locks=json.loads((d/'LOCKS.json').read_text()); now=datetime.datetime.now(datetime.timezone.utc).isoformat()
 if a.action=='status':
  for p in d.rglob('*'):
   if p.is_file(): print(p.relative_to(d),p.read_text(encoding='utf-8'))
  return
 own=[x for x in locks if x['owner']==a.owner and x['task']==a.task]
 if a.action=='reserve':
  if not a.paths or not a.branch: raise ValueError('paths and branch required')
  for x in locks:
   if x in own: raise ValueError('Task already reserved; use progress')
   if x['task']==a.task or any(overlap(p,q) for p in a.paths for q in x['paths']) or set(a.systems)&set(x['systems']): raise ValueError('Conflict: '+x['id'])
  locks.append(dict(id=str(uuid.uuid4()),owner=a.owner,task=a.task,branch=a.branch,paths=a.paths,systems=a.systems,reason=a.text,created=now,updated=now))
 elif a.action in ('progress','complete'):
  if not own: raise ValueError('No owned reservation')
  if a.action=='complete':
   if not a.commit or not a.handoff: raise ValueError('Published commit and handoff required')
   git(root,'fetch','origin',a.branch)
   git(root,'merge-base','--is-ancestor',a.commit,'FETCH_HEAD')
   locks=[x for x in locks if x not in own]
  else:
   for x in own:x['updated']=now
 if a.action=='message':
  msg=dict(sender=a.owner,recipient=a.to,date=now,task=a.task,priority='normal',type=a.kind,content=a.text,files=a.paths,action=a.handoff,status='unread')
  p=d/'messages'/(str(uuid.uuid4())+'.md');p.parent.mkdir(exist_ok=True);p.write_text(json.dumps(msg,ensure_ascii=False,indent=2),encoding='utf-8');return
 (d/'LOCKS.json').write_text(json.dumps(locks,indent=2),encoding='utf-8')
 status=dict(owner=a.owner,ai='Codex' if a.owner=='Denisiel' else 'Antigravity/Claude',status={'reserve':'in_progress','progress':'in_progress','complete':'completed'}[a.action],task=a.task,title=a.text,branch=a.branch,systems=a.systems,paths=a.paths,updated=now,commit=a.commit,progress=a.text,blockers=[],contracts=[],next_action=a.handoff)
 (d/(a.owner+'.md')).write_text(json.dumps(status,ensure_ascii=False,indent=2),encoding='utf-8')
 p=d/'tasks'/(a.task+'.json');p.parent.mkdir(exist_ok=True);p.write_text(json.dumps(status,ensure_ascii=False,indent=2),encoding='utf-8')
def main():
 p=argparse.ArgumentParser();p.add_argument('action',choices=['status','reserve','progress','message','complete']);p.add_argument('--owner',choices=['Denisiel','ivansava0910-lang']);p.add_argument('--task');p.add_argument('--branch',default='');p.add_argument('--paths',nargs='*',default=[]);p.add_argument('--systems',nargs='*',default=[]);p.add_argument('--text',default='');p.add_argument('--commit',default='');p.add_argument('--handoff',default='');p.add_argument('--to',default='');p.add_argument('--kind',choices=['info','warning','request','contract-change','blocker','review-request','completed'],default='info');a=p.parse_args()
 if a.action!='status' and (not a.owner or not a.task or not all(c.isalnum() or c in '-_' for c in a.task)):p.error('owner and safe task ID required')
 repo=pathlib.Path(__file__).resolve().parents[1]; remote=git(repo,'remote','get-url','origin')
 for attempt in range(3):
  with tempfile.TemporaryDirectory(prefix='roblox-coord-') as td:
   root=pathlib.Path(td)/'repo';git(repo,'clone','--quiet','--filter=blob:none','--no-checkout','--branch','coordination','--single-branch',remote,str(root))
   git(root,'sparse-checkout','set','docs/coordination')
   git(root,'checkout','coordination')
   apply(root,a)
   if a.action=='status':return
   git(root,'add','docs/coordination');git(root,'commit','-m','[coordination] '+a.action+' '+a.task)
   try:git(root,'push','origin','HEAD:coordination');print('Published');return
   except subprocess.CalledProcessError:
    if attempt==2:raise
 raise RuntimeError('Publication failed; do not edit')
if __name__=='__main__': main()
