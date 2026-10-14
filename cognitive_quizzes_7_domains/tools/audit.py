#!/usr/bin/env python3
import collections,hashlib,json,pathlib
from read_quizzes import read_analogy,read_trivia
ROOT=pathlib.Path(__file__).resolve().parents[1]
manifest=[];bad=[];count=0
for repo,name in [('stmueller/pebl','pebl'),('uberspot/OpenTriviaQA','OpenTriviaQA'),('jspsych/jspsych-timelines','jspsych-timelines')]:
 tree=json.loads((ROOT/'reports'/(repo.replace('/','_')+'_tree.json')).read_text());lookup={f['path']:f for f in tree['tree'] if f['type']=='blob'}
 for p in sorted((ROOT/'sources'/name).rglob('*')):
  if not p.is_file():continue
  raw=p.read_bytes();rel=p.relative_to(ROOT/'sources'/name).as_posix();expected=lookup[rel]['sha'];actual=hashlib.sha1(('blob '+str(len(raw))+'\0').encode()+raw).hexdigest();count+=1
  if expected!=actual:bad.append(str(p.relative_to(ROOT)))
  manifest.append({'path':p.relative_to(ROOT).as_posix(),'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest(),'upstream_git_blob_matches':expected==actual})
lookup={f['path']:f for f in json.loads((ROOT/'reports/analogy_questions_tree.json').read_text()) if f['type']=='file'}
analogy=[]
for p in sorted((ROOT/'sources/analogy_questions').rglob('*')):
 if not p.is_file():continue
 raw=p.read_bytes();rel=p.relative_to(ROOT/'sources/analogy_questions').as_posix();actual=hashlib.sha1(('blob '+str(len(raw))+'\0').encode()+raw).hexdigest();expected=lookup[rel]['oid'];count+=1
 if expected!=actual:bad.append(str(p.relative_to(ROOT)))
 manifest.append({'path':p.relative_to(ROOT).as_posix(),'bytes':len(raw),'sha256':hashlib.sha256(raw).hexdigest(),'upstream_git_blob_matches':expected==actual})
 if p.suffix=='.jsonl':
  rows=list(read_analogy(p));invalid=[i for i,r in enumerate(rows,1) if not isinstance(r.get('answer'),int) or not 0<=r['answer']<len(r['choice'])]
  analogy.append({'file':str(p.relative_to(ROOT)),'rows':len(rows),'answer_out_of_range_rows':invalid,'sample':rows[:2]})
trivia=[];issues=[];seen=collections.Counter();question_duplicates=0
for p in sorted((ROOT/'sources/OpenTriviaQA/categories').iterdir()):
 if not p.is_file():continue
 rows=list(read_trivia(p));invalid=0
 for r in rows:
  reasons=[];texts=[c['text'] for c in r['choices']]
  if not r['question']:reasons.append('empty_question')
  if len(texts)<2:reasons.append('fewer_than_two_options')
  matches=texts.count(r['answer_text'])
  if matches!=1:reasons.append('answer_text_not_unique_exact_match')
  if len(set(texts))<len(texts):reasons.append('duplicate_options')
  key=(r['question'],r['answer_text']);question_duplicates+=seen[key]>0;seen[key]+=1
  if reasons:invalid+=1;issues.append({'file':str(p.relative_to(ROOT)),'source_line':r['source_line'],'reasons':reasons})
 trivia.append({'file':str(p.relative_to(ROOT)),'rows':len(rows),'flagged_rows':invalid,'sample':rows[:2]})
(ROOT/'reports/upstream_file_manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2))
(ROOT/'reports/quiz_quality.json').write_text(json.dumps({'analogy':analogy,'trivia':trivia,'trivia_review_items':issues,'trivia_repeated_question_answer_rows':question_duplicates,'note':'Exact text matches only; flags require source review, not automatic correction. Original files and duplicates are retained.'},ensure_ascii=False,indent=2))
summary={'source_files_verified':count,'upstream_blob_mismatches':bad,'analogy_rows':sum(r['rows'] for r in analogy),'analogy_answer_errors':sum(len(r['answer_out_of_range_rows']) for r in analogy),'trivia_rows':sum(r['rows'] for r in trivia),'trivia_review_rows':len(issues),'trivia_repeated_question_answer_rows':question_duplicates}
(ROOT/'reports/summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2));print(json.dumps(summary,ensure_ascii=False))
if bad:raise ValueError('Upstream checksum mismatch')
