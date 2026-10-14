#!/usr/bin/env python3
import json,pathlib
ROOT=pathlib.Path(__file__).resolve().parents[1]
def pebl(name,title,subtype):return {'source':'pebl','title':title,'kind':'interactive_task_source','subtype':subtype,'path':'sources/pebl/battery/'+name,'license':'GPL-2.0 baseline; preserve COPYING and any asset-specific conditions','fixed_question_count':None}
def timeline(name,title,subtype):return {'source':'jspsych-timelines','title':title,'kind':'interactive_task_source','subtype':subtype,'path':'sources/jspsych-timelines/packages/'+name,'license':'MIT','fixed_question_count':None}
def data(name,title,path,license,count):return {'source':name,'title':title,'kind':'fixed_multiple_choice_dataset','path':path,'license':license,'fixed_question_count':count}
def make(code,name,scope,resources,note):return {'domain_code':code,'domain_name_ko':name,'interpretation':scope,'mapping_basis':'Development content mapping inferred from original task descriptions and code; not validated clinical domain labels.','resources':resources,'notes':note}
domains=[
make('visuospatial','시공간 능력','심적 회전·공간 패턴·공간 순서 기억',[pebl('rotation','Mental Rotation','mental_rotation'),pebl('matrixrotation','Matrix Rotation','matrix_rotation'),pebl('corsi','Corsi Blocks','visuospatial_sequence_memory')],'Corsi는 공간 작업기억 과제이며 장기 기억·일화 기억과 동일하지 않습니다.'),
make('executive','집행 기능','계획·반응 억제·간섭 통제',[pebl('tol','Tower of London','planning'),pebl('stroop-color','Color Stroop','interference_control'),pebl('gonogo','Go/No-Go','response_inhibition'),timeline('go-nogo','Go/No-Go','response_inhibition'),timeline('hearts-and-flowers','Hearts and Flowers','executive_control'),timeline('arrow-flanker','Arrow Flanker','interference_control')],'논리 퀴즈만으로 집행 기능 전체를 대체하지 않습니다. 주의집중 영역과 일부 과제가 겹칩니다.'),
make('language','언어 능력','언어 유추·단어 여부 판단',[data('analogy_questions','Analogy Questions','sources/analogy_questions/dataset','CC-BY-NC-4.0 per dataset card',9672),pebl('lexicaldecision','Lexical Decision','lexical_access')],'영어 원본입니다. 한국어 번역·문항 의미 검수는 하지 않았습니다. Lexical Decision은 객관식 문항 풀이와 형식이 다릅니다.'),
make('long_term_memory','장기 기억','이 패키지에서는 의미 기억/기존 지식 회상 중심',[data('OpenTriviaQA','OpenTriviaQA','sources/OpenTriviaQA/categories','CC-BY-SA-4.0',49716)],'일화 기억은 장기 기억의 하위 유형입니다. 여기서는 중복 구분을 위해 의미 기억으로 해석했습니다. 일반 지식 퀴즈 점수는 장기 기억 능력의 임상 측정값이 아닙니다. 지연 회상 프로토콜은 별도 설계·검증이 필요합니다.'),
make('episodic_memory','일화 기억','실험에서 새로 학습한 단어·단어쌍의 회상/재인',[pebl('freerecall','Free Recall','studied_item_recall'),pebl('pairedassociates','Paired Associate Learning','associative_recall_recognition'),timeline('false-memory','DRM False Memory','studied_item_recognition_false_memory')],'개인의 실제 생활 경험을 묻는 자전적 기억 데이터셋은 아닙니다. Free Recall 기본 delay는 1000ms로 긴 지연 회상 검사가 아닙니다. DRM은 특히 허위 기억과 재인을 다루며 임상용 기본 기억 검사를 대체하지 않습니다.'),
make('processing_speed','처리 속도','단순/선택 반응 및 부호 대응',[pebl('srt','Simple Reaction Time','simple_reaction_time'),pebl('crt','Choice Reaction Time','choice_reaction_time'),pebl('digitsymbol','Digit Symbol','symbol_mapping_speed')],'원본 과제 코드를 확보했으며 실행·반응시간 정확도는 검증하지 않았습니다. 기기·입력·시각/운동 조건이 기록에 영향을 줄 수 있습니다.'),
make('attention','주의집중력','지속적 주의·선택적 주의·주의 방향 전환',[pebl('pcpt','Continuous Performance Task','sustained_attention'),pebl('vigilance','Vigilance','sustained_attention'),timeline('arrow-flanker','Arrow Flanker','selective_attention'),timeline('spatial-cueing','Spatial Cueing','spatial_attention'),timeline('go-nogo','Go/No-Go','attention_inhibition')],'정적 문제은행 대신 자극·표적·방해자·응답 규칙을 포함한 수행 과제 소스입니다. 집행 기능 영역과 일부 과제가 겹칩니다.')]
for d in domains:
 for r in d['resources']:
  if not (ROOT/r['path']).exists():raise ValueError('missing '+r['path'])
 folder=ROOT/'domains'/d['domain_code'];folder.mkdir(parents=True,exist_ok=True)
 (folder/'index.json').write_text(json.dumps(d,ensure_ascii=False,indent=2))
 text=f"# {d['domain_name_ko']}\n\n{d['interpretation']}\n\n| 콘텐츠 | 형식 | 원본 위치 |\n|---|---|---|\n"
 for r in d['resources']:text+=f"| {r['title']} | {'객관식 문항' if r['kind'].startswith('fixed') else '수행 과제 원본'} | `{r['path']}` |\n"
 text+='\n'+d['notes']+'\n\n원본은 패키지 최상위 sources에 한 번씩 보존했습니다. 영역별 분류는 개발을 위한 내용 매핑이며 임상적 영역 라벨이 아닙니다.\n'
 (folder/'README_ko.md').write_text(text)
(ROOT/'domain_index.json').write_text(json.dumps({'download_date':'2026-10-02','unique_requested_domains':7,'duplicate_request_collapsed':'집행 기능','domains':domains},ensure_ascii=False,indent=2))
print('indexed',len(domains),'domains; all source paths exist')
