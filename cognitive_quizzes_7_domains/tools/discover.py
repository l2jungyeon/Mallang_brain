import concurrent.futures,json,pathlib,urllib.request
ROOT=pathlib.Path(__file__).resolve().parents[1]
def get(repo):
 with urllib.request.urlopen(urllib.request.Request('https://api.github.com/repos/'+repo+'/git/trees/HEAD?recursive=1',headers={'User-Agent':'quiz-resource-preparation'}),timeout=60) as r:d=json.load(r)
 (ROOT/'reports'/(repo.replace('/','_')+'_tree.json')).write_text(json.dumps(d,indent=2))
 files=[f for f in d['tree'] if f['type']=='blob'];print(repo,'sha',d['sha'],'files',len(files),'truncated',d.get('truncated'),flush=True)
 if 'pebl' in repo: print('battery dirs',sorted({f['path'].split('/')[1] for f in files if f['path'].startswith('battery/')}),flush=True)
 else:print('paths',[(f['path'],f.get('size')) for f in files if '/' not in f['path'] or any(x in f['path'] for x in ['false-memory','free-recall','recognition'])][:100],flush=True)
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as ex:list(ex.map(get,['stmueller/pebl','uberspot/OpenTriviaQA','jspsych/jspsych-timelines']))
