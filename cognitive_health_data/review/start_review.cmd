@echo off
setlocal
cd /d "%~dp0..\.."
if exist "backend\.venv\Scripts\python.exe" (
  "backend\.venv\Scripts\python.exe" "cognitive_health_data\tools\serve_quiz_review.py" --open
) else (
  py -3 "cognitive_health_data\tools\serve_quiz_review.py" --open
)
if errorlevel 1 pause
