"""Read downloaded native quiz formats; does not create app Quiz schemas."""
import json,pathlib,re

def read_analogy(path):
 with pathlib.Path(path).open(encoding='utf-8-sig') as f:
  for line in f:
   if line.strip():yield json.loads(line)

def read_trivia(path):
 p=pathlib.Path(path);decoded=[]
 for raw_line in p.read_bytes().splitlines():
  try:decoded.append(raw_line.decode('utf-8-sig'))
  except UnicodeDecodeError:
   try:decoded.append(raw_line.decode('cp1252'))
   except UnicodeDecodeError:decoded.append(raw_line.decode('latin-1'))
 text='\n'.join(decoded);blocks=[];start=None;current=[]
 for line_no,line in enumerate(text.splitlines(),1):
  if line.startswith('#Q '):
   if current:blocks.append((start,current))
   start=line_no;current=[line]
  elif start is not None:current.append(line)
 if current:blocks.append((start,current))
 for source_line,lines in blocks:
  question=[lines[0][3:]];answer=None;choices=[];in_question=True
  for line in lines[1:]:
   if line.startswith('^ '):answer=line[2:];in_question=False
   elif re.match(r'^[A-Z] ',line):choices.append({'label':line[0],'text':line[2:]});in_question=False
   elif in_question:question.append(line)
   elif line.strip() and choices:choices[-1]['text']+='\n'+line
  yield {'source_file':p.name,'source_line':source_line,'question':'\n'.join(question).strip(),'answer_text':answer,'choices':choices}
