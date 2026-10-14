#!/usr/bin/env python3
"""Download fixed-revision open quiz/task sources; preserve original source files."""
import concurrent.futures,json,pathlib,tarfile,urllib.request,urllib.parse,time,shutil
ROOT=pathlib.Path(__file__).resolve().parents[1];STAGE=ROOT.parent/'download_stage';STAGE.mkdir(exist_ok=True)
PEBL_TASKS=['rotation','matrixrotation','corsi','stroop-color','tol','gonogo','lexicaldecision','freerecall','pairedassociates','srt','crt','digitsymbol','pcpt','vigilance']
TIMELINES=['arrow-flanker','false-memory','go-nogo','hearts-and-flowers','spatial-cueing']
def fetch(url,p):
 p.parent.mkdir(parents=True,exist_ok=True)
 for attempt in range(3):
  try:
   with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'open-cognitive-resources/1.0'}),timeout=60) as r,p.with_suffix(p.suffix+'.part').open('wb') as f:shutil.copyfileobj(r,f,4*1024*1024)
   p.with_suffix(p.suffix+'.part').replace(p);return
  except Exception:
   if attempt==2:raise
   time.sleep(1)
def github(repo):
 tree=json.loads((ROOT/'reports'/(repo.replace('/','_')+'_tree.json')).read_text());rev=tree['sha'];name=repo.split('/')[-1];arc=STAGE/(name+'.tar.gz');fetch(f'https://codeload.github.com/{repo}/tar.gz/{rev}',arc)
 dest=ROOT/'sources'/name;dest.mkdir(parents=True,exist_ok=True);n=0
 with tarfile.open(arc,'r:gz') as tf:
  for member in tf:
   if not member.isfile():continue
   rel=pathlib.Path(*pathlib.PurePosixPath(member.name).parts[1:]);s=rel.as_posix()
   if any(part.startswith('.') for part in rel.parts):continue
   if repo=='stmueller/pebl':keep=s in ['LICENSE','COPYING','README.md'] or any(s.startswith('battery/'+x+'/') for x in PEBL_TASKS) or s.startswith(('media/','pebl-lib/'))
   elif repo=='jspsych/jspsych-timelines':keep=s in ['LICENSE','README.md','package.json'] or any(s.startswith('packages/'+x+'/') for x in TIMELINES)
   else:keep=s in ['LICENSE','README.md'] or s.startswith('categories/') or (s.startswith('util/') and s.endswith('.py'))
   if not keep:continue
   p=(dest/rel).resolve()
   if not p.is_relative_to(dest.resolve()):raise ValueError('unsafe archive path')
   p.parent.mkdir(parents=True,exist_ok=True)
   with tf.extractfile(member) as f,p.open('wb') as out:shutil.copyfileobj(f,out)
   n+=1
 print('COMPLETE',repo,'files',n,flush=True)
 return {'source':repo,'revision':rev,'kind':'github','files':n,'url':'https://github.com/'+repo}
def analogy():
 repo='relbert/analogy_questions'
 with urllib.request.urlopen('https://huggingface.co/api/datasets/'+repo,timeout=60) as r:meta=json.load(r)
 rev=meta['sha']
 with urllib.request.urlopen(f'https://huggingface.co/api/datasets/{repo}/tree/{rev}?recursive=true&limit=1000',timeout=60) as r:tree=json.load(r)
 (ROOT/'reports/analogy_questions_tree.json').write_text(json.dumps(tree,indent=2))
 files=[f for f in tree if f['type']=='file' and (f['path']=='README.md' or f['path'].startswith('dataset/'))]
 def one(f):
  p=ROOT/'sources/analogy_questions'/f['path'];fetch(f'https://huggingface.co/datasets/{repo}/resolve/{rev}/'+urllib.parse.quote(f['path']),p)
  if p.stat().st_size!=f['size']:raise ValueError('size mismatch')
 with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:list(pool.map(one,files))
 print('COMPLETE',repo,'files',len(files),flush=True)
 return {'source':repo,'revision':rev,'kind':'huggingface','files':len(files),'url':'https://huggingface.co/datasets/'+repo}
if __name__=='__main__':
 jobs=[lambda:github('stmueller/pebl'),lambda:github('uberspot/OpenTriviaQA'),lambda:github('jspsych/jspsych-timelines'),analogy]
 with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:results=list(pool.map(lambda f:f(),jobs))
 (ROOT/'reports/sources.json').write_text(json.dumps(results,ensure_ascii=False,indent=2))
