#!/usr/bin/env python3
"""Extract original DRM list literals, without rewriting or translating words."""
import json,pathlib,re
ROOT=pathlib.Path(__file__).resolve().parents[1];p=ROOT/'sources/jspsych-timelines/packages/false-memory/src/index.ts'
s=p.read_text();rows=[]
for lure,words in re.findall(r'lure:\s*("(?:[^"\\]|\\.)*")\s*,\s*word_list:\s*(\[[^\]]*\])',s):rows.append({'lure':json.loads(lure),'word_list':json.loads(words)})
if len(rows)!=12 or any(len(r['word_list'])!=15 for r in rows):raise ValueError('Unexpected original list shape')
out=ROOT/'stimuli/episodic_memory';out.mkdir(parents=True,exist_ok=True)
(out/'drm_word_lists.json').write_text(json.dumps({'source_path':str(p.relative_to(ROOT)),'source_url':'https://github.com/jspsych/jspsych-timelines','license':'MIT per original repository','notes':'Original list literals only. Studied lists and lure correctness are determined by the experiment configuration, not by a fixed universal answer key.','lists':rows},ensure_ascii=False,indent=2))
print('DRM lists',len(rows),'word tokens',sum(len(r['word_list']) for r in rows),'lures',len(rows))
