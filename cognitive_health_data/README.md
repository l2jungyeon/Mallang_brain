# 한국어 인지 건강 활동 콘텐츠

기준일: 2026-10-30. `project_resources/research/COGNITIVE_HEALTH_APP_CODEX_REFERENCE/`의 두 문서를 검토해 새 자료와 기존의 필요한 과제만 연결했다. 연구 문서 원문은 수정하지 않았다. 이 콘텐츠는 활동용이며 선별검사 문항·규준·임상 채점이 아니다.

## 폴더 구성

인지 건강 프로그램 데이터와 개발 도구를 이 폴더에 모았다. 프로젝트 루트에서 실행하는 명령을 아래에 제공한다.

```text
cognitive_health_data/
  README.md
  bundled/       # 앱에 포함하는 카탈로그·그림·원본 규준·출처
    images/
  curation/      # 선별 설정과 과거 폐기 실행 기록
  references/    # 기존 과제 소스·한국어 demo·라이선스·영역별 인덱스
  tools/         # 다운로드·오프라인 생성·검증 도구
  raw/           # 개발용 다운로드 캐시: Git 제외, 앱에 미포함
```

이전 `assets/training/` → `bundled/`, `content/` → `curation/`, `cognitive_quizzes_7_domains/` → `references/`, 관련 루트 `tools/` 스크립트 → `tools/`, `build/training_sources/` → `raw/`로 옮겼다. 이 안내는 폴더 루트로 이동했다. 이동 직후 597파일의 바이트 일치를 확인하고 카탈로그/인덱스/코드의 경로만 재생성·수정했다. 그림·원본 소스·라이선스·선별 설정과 문항의 의미/정답은 유지했다. 과거 폐기 실행 기록 안의 경로는 실행 당시 증거이므로 바꾸지 않았다.

Flutter의 `pubspec.yaml`에는 **bundled/와 bundled/images/만** 등록한다. `lib/`의 실행기·기존 자체 문항 코드·자동 생성 Dart 공급 파일과 `test/`는 앱 코드/테스트로서 기존 위치를 유지한다. 연구 문서는 `project_resources/research/`에 보존한다.

## 개발자용 웹 검토 — 2026-11-01

Flutter 앱이나 emulator를 실행하지 않고 브라우저에서 전체 내용을 확인할 수 있다. Windows에서 [start_review.cmd](review/start_review.cmd)를 더블클릭하거나 프로젝트 루트 PowerShell에서 실행한다.

```powershell
backend/.venv/Scripts/python cognitive_health_data/tools/serve_quiz_review.py --open
```

주소: **http://127.0.0.1:8765/**. 터미널의 Ctrl+C로 종료한다. 포트가 사용 중이면 기존 검토 화면을 확인하거나 `--port 8766 --open`을 사용한다. 이 서버는 Python 표준 라이브러리만 쓰는 읽기 전용 로컬 검토 도구이며 FastAPI/LLM/DB가 필요하지 않다. `index.html`을 파일로 직접 여는 대신 위 실행 파일/명령을 사용한다.

- 인지 영역·활동 유형·고정/학습/생성 구분·검색·검토 상태로 필터링하고 이전/다음 항목을 확인한다.
- **카탈로그 300개 전체 + 카탈로그 밖의 기존 생성형 11유형**을 구분해 제공한다. 모든 29유형을 열 수 있다. 생성형은 실제 앱 코드에서 추출한 표본이며 가능한 모든 무작위 배치를 유한 문항 목록으로 표현하지 않는다.
- 실제 그림·질문·보기·정답·출처와 원본 JSON을 확인한다. 기억 자료를 가린 뒤 답하기, 격자 선택, 선 연결 회전, 탑 이동을 시도할 수 있다. 제한시간·원래 앱의 반응시간/녹음·화면 배치를 재현하는 도구는 아니다.
- 지원 난이도와 예시 seed를 선택한다. 원본 QA 설정이 앱 지원 수준을 넘으면 미지원으로 표시한다. 카탈로그와 앱의 영역 분류가 다른 항목도 표시하며 어느 한쪽으로 조용히 덮어쓰지 않는다.
- ‘확인 완료/수정 필요’와 메모는 **이 브라우저의 개발자 검토 기록**으로만 저장한다. 문제 원본이나 사용자 수행 기록은 수정/저장하지 않는다. JSON 내려받기/불러오기로 보관·전달할 수 있으며 카탈로그+생성 코드 버전이 다르면 불러오기를 차단한다. 브라우저 데이터 삭제 시 지워질 수 있으므로 필요한 검토는 JSON으로 내려받는다.

`review/app_trials.json`은 웹에서 별도로 퀴즈를 새로 만든 결과가 아니다. `test/export_quiz_review_test.dart`가 앱의 `LocalProgramContentRepository`를 호출해 뽑은 실제 자극이다. 현재 300항목·11기존 유형에 1,404개의 수준/seed 표본이 있으며, 같은 문항의 보기 순서나 수준 변형을 별개 고정 문항 수로 합산하지 않는다. 원본 JSON과 ‘실제 앱 생성 예시 JSON’을 각각 볼 수 있다.

카탈로그나 문제 생성 코드가 바뀌면 오래된 예시를 보여주는 대신 서버 시작을 차단한다. 그때만 다음 명령으로 다시 추출한다. **재추출에는 기존 Flutter SDK가 필요하지만, 일반 웹 조회에는 필요하지 않다.** 앱이나 emulator를 띄우지는 않는다.

```powershell
backend/.venv/Scripts/python cognitive_health_data/tools/export_quiz_review.py
backend/.venv/Scripts/python -m unittest discover -s cognitive_health_data/tools -p 'test_*.py'
```

2026-11-01 검증: 실제 앱 추출 테스트 1개·Python 9개 통과, Chrome에서 300항목+11유형 렌더링/필터/그림/정답/학습/격자/Net/메모/미지원 표시 등 648확인 통과. `dart format lib test` 61파일 변경 0, analyze 성공, 전체 Flutter 181개 통과·7개 건너뜀(live HTTP 6개+일반 실행에서 건너뛰는 추출 전용 1개). `build/quiz_review/quiz-review.png`는 실제 Chrome 캡처다. `/test/browser-smoke.html`에서 브라우저 확인을 재현할 수 있으며 테스트 전 검토 메모는 복원한다. Flutter/Android 앱 변경·APK 빌드·사용자 수동 확인은 이번에 수행하지 않았다. 기존 앱 흐름은 회귀 테스트로 확인했다.

## GitHub Pages로 공유하기

현재 검토 화면은 GitHub Pages의 `/Mallang_brain/` 같은 하위 경로에서도 실행할 수 있다. `.github/workflows/quiz-review-pages.yml`이 검증 후 공개용 파일만 배포한다. Python/FastAPI는 방문자에게 필요하지 않고, 문제 생성이나 유료 API 호출도 수행하지 않는다. 공식 설정 참고: [GitHub Pages custom workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages).

### 처음 공개하는 순서

1. GitHub의 `wldnd7145/Mallang_brain` 저장소 → **Settings → Pages → Build and deployment → Source → GitHub Actions**를 선택한다. GitHub Free는 공개 저장소에서 Pages를 사용할 수 있다. 비공개 저장소는 계정 플랜에 따라 이용 가능 여부가 다르므로 공개 범위를 임의로 변경하지 않는다.
2. 프로젝트 루트에서 이번 변경 파일을 검토하고 commit/push한다. 기존 `Progress.md` 변경은 아래 staging에 포함하지 않는다.

   ```powershell
   git add .github/workflows/quiz-review-pages.yml cognitive_health_data/review cognitive_health_data/tools/build_quiz_review_site.py cognitive_health_data/tools/test_quiz_review_site.py cognitive_health_data/README.md README.md project_resources/docs/04_ROADMAP.md project_resources/docs/05_DECISIONS_AND_CHECKS.md
   git diff --cached --stat
   git commit -m "feat: 퀴즈 검토 웹페이지 GitHub Pages 배포 지원"
   git push origin main
   ```

3. 저장소 **Actions → Publish quiz review**에서 `build`와 `deploy`가 모두 초록색인지 확인한다. 이미 올린 후 Pages를 켰다면 **Run workflow → main → Run workflow**로 다시 실행한다.
4. **Settings → Pages → Visit site**로 주소를 확인하고 공유한다. 기본 주소는 `https://wldnd7145.github.io/Mallang_brain/`이며, 배포 전에는 접속 성공으로 간주하지 않는다.
5. 다른 브라우저/기기에서 범주 선택 → 그림 문제 → 정답 보기 → 기억 자료 가리기 → 메모 → 검토 JSON 내려받기/불러오기를 확인한다. 실제 공개 주소와 사용자 수동 확인은 **미확인**이다.

이후 관련 파일을 `main`에 push하면 같은 workflow가 갱신한다. `workflow_dispatch`로 수동 실행할 수도 있다. GitHub Actions 권한/Pages 사용이 조직 설정으로 제한된 저장소에서는 해당 설정을 먼저 확인한다.

### 공개 파일과 기록 범위

`tools/build_quiz_review_site.py`는 `build/quiz_review_site/`에 화면 HTML/JS/CSS, 문제·개념·실제 앱 표본 JSON, PNG 60개, 출처/라이선스, `.nojekyll`만 복사한다. **현재 총 70개 파일**이다. 저장소 전체나 `backend/`, `.env`, `raw/`, 사용자 입력/검토 메모를 배포 artifact에 복사하지 않는다. 문제와 정답은 검토 페이지 방문자에게 공개된다.

검토 메모는 각자의 브라우저에 남는다. 다른 사람과 자동 동기화되지 않으며 JSON 내보내기/불러오기로 전달한다. 로컬 `127.0.0.1`에서 만든 메모도 GitHub Pages로 자동 이전되지 않으므로 필요하면 JSON으로 옮긴다. 앱 사용자 기록/DB를 추가하는 작업은 아니다.

기존 앱 저장소를 비공개로 유지하면서 무료 Pages를 쓰려면 아래 도구로 만든 **`build/quiz_review_site/` 안의 파일들만** 별도 공개 저장소의 루트에 올린 뒤, 그 저장소의 Pages를 **Deploy from a branch → main → /(root)**로 설정할 수 있다. 이 경우 해당 저장소의 Pages 주소를 공유하고 갱신 시 새 공개 파일로 교체한다. 원래 프로젝트 전체를 별도 저장소에 복사할 필요는 없다.

### 로컬에서 배포 파일 확인

```powershell
backend/.venv/Scripts/python -m unittest discover -s cognitive_health_data/tools -p 'test_*.py'
backend/.venv/Scripts/python cognitive_health_data/tools/build_quiz_review_site.py
backend/.venv/Scripts/python -m http.server 8766 --bind 127.0.0.1 --directory build/quiz_review_site
```

`http://127.0.0.1:8766/`에서 확인하고 Ctrl+C로 종료한다. 서버/빌드 모두 표준 Python만 필요하다. 기존 출력에 관련 없는 파일이 섞이면 빌드가 중단된다. 다른 빈 폴더를 `--output build/quiz_review_site_new`로 지정할 수 있으며 도구가 임의로 폴더를 삭제하지 않는다.

Flutter 콘텐츠/카탈로그와 표본 버전이 다르면 배포도 중단한다. 이때 기존 `export_quiz_review.py`로 표본을 다시 추출·검증하고 `app_trials.json`과 관련 변경을 함께 commit한다. GitHub workflow는 Flutter를 설치하거나 새 문제를 생성하지 않는다.

2026-11-01 실제 확인: Python 13개 통과(기존 9개+정적 배포 검사 4개), 공개 파일 70개 생성, `/Mallang_brain/` 하위 경로의 Chrome 648확인 통과. 첫 Chrome 실행은 실행 환경의 GPU 프로세스 오류로 종료됐고, 격리된 새 headless 프로필과 `--no-sandbox --disable-software-rasterizer`를 사용한 로컬 검증 재실행은 통과했다. 이 브라우저 실행 옵션은 테스트 환경에만 사용하고 배포 파일/사용자 안내에는 적용하지 않는다. GitHub Actions 원격 실행·실제 공개 접속·사용자 수동 확인은 미실행이다. Flutter/Dart·Android 코드/설정 변경이 없어 format/analyze/Flutter test/APK를 이번 작업에서는 재실행하지 않았다.

## 실제 연결 범위

선별 카탈로그는 **300개 콘텐츠·검증 단위**다. 300개의 서로 다른 고정 객관식 문항이라는 뜻은 아니다. 기존 자체 한국어 문제와 비언어 생성 실행기도 재사용한다.

| 집계 단위 | 수 | 내용 |
|---|---:|---|
| 고정 문항 | 132 | 그림 이름 자기 확인 24, 그림 선택 24, 문장 역할 24, 범주 선택 24, 사물 용도 24, 유추 12 |
| 학습/회상 세트 | 72 | 이야기 24, 짝 기억 24, 자유 회상 12, 연관 단어 재인 12 |
| 생성 규칙 검증 사례 | 96 | 격자 따라 그리기·선 연결·탑·규칙 전환·시각 탐색·간섭 방향·기호 짝·선택 반응 각 12 |

영역별 배분: 언어 72, 의미 기억 60, 일화 기억 72, 시공간 24, 집행 기능 24, 주의 24, 처리속도 24. 문항 수를 영역별로 같게 맞추지는 않았다. 반복 생성 가능한 비언어 유형과 학습/회상 세트를 고정 문항과 같은 수량으로 해석하지 않는다.

기존 20유형에 **그림 이름 말하기·그림 고르기·문장 역할 찾기·범주 고르기·이야기 기억·격자 따라 그리기·선 연결·규칙 전환·시각 탐색** 9유형을 추가했다. 실행기는 총 29유형을 지원하며 새 카탈로그가 직접 공급하는 유형은 18개다. 남은 기존 유형은 검증해 둔 자체 생성 문제를 사용한다. 회차는 검사 결과와 콘텐츠 지원 수준에 따라 섞으며 모든 유형/300개를 한 번에 수행하지 않는다.

## 출처·권리·가공

| 출처 | 실제 사용 | 이용 조건과 변경 |
|---|---|---|
| [MultiPic v9](https://doi.org/10.6084/m9.figshare.19328939.v9) | 60개 개념·원본 300×300 PNG, 한국어 명명 자료 | CC BY 4.0. 원본 PNG는 변경하지 않음. 자체 범주·문항·기억 세트를 추가. 원본 파일 MD5와 선택 이미지 SHA256 확인 |
| [Storybooks Canada 0001](https://www.storybookscanada.ca/stories/ko/0001/), [0087](https://www.storybookscanada.ca/stories/ko/0087/), [0294](https://www.storybookscanada.ca/stories/ko/0294/) | 한국어 이야기 **3작품**에서 24개의 짧은 학습 에피소드 | 각 작품 CC BY 3.0 확인. 본문을 줄이고 바꾸어 질문/보기를 자체 작성. 삽화·음성 미포함. 24편의 별개 이야기로 집계하지 않음 |
| 자체 제작 | 문장·용도·유추 문항, 비언어 생성 규칙 | 프로젝트 MIT. PEBL/jsPsych 과제 설명과 Net 설계를 참고했으나 새 GPL/C 소스 이식은 하지 않음 |

작품명·작가·삽화가·번역자·원본 URL·변경 내역은 [NOTICE](bundled/NOTICE.md)와 [sources.json](bundled/sources.json)에 보존하고 앱의 출처 펼침 영역에도 표시한다. 원자료 이용허락과 앱에서 가공한 활동의 임상적 유효성은 별개다.

MultiPic의 한국어 명명 수치는 `concepts.json`의 원본 항목 번호·원문 값·측정명·모집단과 함께 남겼다. 한국어 자료의 응답자 수는 78명이며 고령자 표본 여부는 확인되지 않았다. 원자료 수치를 앱 난이도·인지 점수로 변환하지 않는다. 앱 난이도는 `difficulty_parameters`의 개발용 규칙이고 사용자 파일럿은 미실행이다.

**이번에 사용하지 않은 후보:** 한국어기초사전 대량 파일은 다운로드 크기 상한 80MB를 초과해 반입하지 않았다. KN14/KN15와 일부 이야기의 NC 조건, KLP/HR의 미확인 다운로드·자극 권리 등은 보류했다. CNT는 첫 60개 그림 팩에 필요하지 않아 추가하지 않았다. 새로운 후보가 연구 문서에 있다는 이유로 모두 연결됐다고 표시하지 않는다. 기본 다운로드 도구도 실제 사용하는 3작품과 MultiPic만 받는다.

## 기존 자료 정리

- 유지: 자체 한국어 문항·13활동 회귀 참조, 비언어 실행기, PEBL 14과제/jsPsych 5구현의 규칙 참조·라이선스. 이 원본 소스 폴더는 앱 asset에 포함하지 않는다.
- 폐기: Analogy Questions·OpenTriviaQA 전체 영문 은행, 옛 DRM 자극 파일, 중복 `assets/datasets/`, 옛 변환 도구와 보고서. 영어 어법·문화권 지식·단어 관계 의존, 번역 후 판정 변화와 불필요한 용량을 피한다. 연관 단어 활동 자체는 유지하고 한국어 개념 풀의 학습/재인으로 교체했다. 원 DRM 규준과 동등한 검사로 부르지 않는다.
- 실제 제거: **218파일, 58,800,900바이트**. [실행 기록](curation/legacy_retirement.json). Git 이력을 지우거나 관계없는 코드/사용자 변경을 삭제하지 않았다. 이번 폴더 통합에서 추가 데이터 폐기는 하지 않았다.

## 코드·데이터 경계

`curation/training_curations.json` + `raw/`의 개발용 원자료 → `tools/build_training_pack.py` → `bundled/{catalog,concepts,sources,manifest}.json`·PNG·NOTICE + 동일 카탈로그의 `lib/features/programs/training_catalog.g.dart` → `TrainingCatalog` → 기존 `ProgramContentRepository` → 회차 구성/난이도 정책 → 공통 controller/renderer.

고정 문항과 생성 사례를 `unit_type`으로 분리한다. ID·원본 항목·개념·자극/판정·실제 파라미터·언어·예상 시간·출처/라이선스/버전·번역/검수 상태를 보존한다. 생성 사례의 seed는 검증용 입력이며, 실제 실행기의 난이도 파라미터가 자극 수·칸 수·이동/규칙 부담을 바꾼다. 라벨만 변경하지 않는다.

- 그림 이름은 답을 가린 채 말하고 정답을 확인하는 **자기 확인**이다. ASR/문자열 자동 채점·난이도 승급 근거로 쓰지 않는다. 그림 이미지 오류는 기술 중단으로 분리한다.
- 이야기는 읽기 완료 버튼을 누른 뒤 본문을 가린다. 학습 중 자동 종료하지 않고 읽기 완료~응답 시작의 실제 간격을 기록한다.
- 연관 단어 재인은 학습 단어와 처음 보는 단어를 분리하고 같은 블록의 학습 목록을 유지한다. 회상 입력은 허용 동의어 정규화와 중복 제거를 적용하고 원문 입력 문자열은 이력에 남기지 않는다.
- 격자는 목표와 응답을 실제 칸으로, Net은 회전 가능한 선으로 표시한다. 경계 이탈·끊김·고리를 검사하고 고정 칸은 회전하지 않는다. 풀이 도달 가능성은 별도 solver로 확인한다.
- 회차 선택·오답률 자동 난이도·중단/늦은 응답 차단을 재사용한다. 별도 연습·수동 난이도·일반 문제 제한시간을 추가하지 않는다. 개인 기록/난이도는 현재 프로세스 메모리만 사용한다.
- 앱 실행 중 원자료 다운로드·번역·LLM 호출·서버 DB가 필요하지 않다. 기존 HTTP 모드의 서버 카탈로그 오류 처리는 유지한다. API 계약/백엔드는 변경하지 않았다.
- 선별검사에는 별도 ID를 사용한다. 팀의 실제 선별 단어/그림 풀이 오면 **개념 중복을 다시 검사**해야 한다. 현재 미제공 풀과의 완전한 분리를 확인했다고 주장하지 않는다.

## 재현과 자동 검증

프로젝트 루트 PowerShell:

```powershell
# 원자료를 새로 받아야 할 때만 실행: 공개 출처 네트워크 필요
backend/.venv/Scripts/python cognitive_health_data/tools/fetch_training_sources.py
# cognitive_health_data/raw의 검증된 원본으로 오프라인 재생성
backend/.venv/Scripts/python cognitive_health_data/tools/build_training_pack.py
backend/.venv/Scripts/python cognitive_health_data/tools/test_training_pack.py
dart format lib test
flutter analyze
flutter test
flutter build apk --debug
```

2026-10-30 폴더 통합 후 실제 실행 결과: Python 5개 통과, format 57파일(경로 수정 3파일 포맷), analyze 오류 없음, Flutter **175개 통과·live HTTP 6개 건너뜀**, debug APK 성공. 새로운 유형·그림 표시/정답 가림·수동 학습·실제 회상 간격·동의어·격자 입력·Net 연결/고리·전체 유형 작은 화면·기존 CDT/음성/결과·가이드라인·추천/난이도 회귀를 포함한다. live HTTP/실제 모델/유료 LLM/기기 확인 성공을 뜻하지 않는다. 이번 작업에서 OpenAI 요청은 하지 않았다.

자산 원본 합계 **2,814,443바이트**, APK 내부 압축 자산 **1,986,602바이트**, PNG 60개 포함·raw/references/curation/tools 및 옛 asset 경로 0개를 ZIP으로 확인했다. debug APK 전체는 175,343,061바이트이며 release 용량이 아니다. 폴더 이동 전 직전 debug APK보다 910바이트 증가했다. 최초 영문 데이터셋 교체 전 APK와의 증가량은 비교 기준이 없어 미측정이다. 생성된 JSON을 앱 코드에도 포함하므로 자산 크기가 전체 증가량과 같지 않다. 시작/전환은 widget 테스트에서 확인했으며 실제 기기 성능 수치는 미측정이다.

## 사용자 기기 확인 — 미확인

```powershell
flutter devices
flutter run -d emulator-5554 --dart-define=ANALYSIS_MODE=mock
```

장치 ID는 실제 목록에 맞춘다. 자산이 바뀌었으므로 앱을 완전히 다시 실행한다.

1. debug 홈의 전체 활동 확인에서 새 9유형을 각각 연다. 이는 테스트 진입이고 일반 회차는 29개 전체를 강제하지 않는다.
2. 그림 이름이 미리 노출되지 않는지, 실제 PNG·선택지·정답 확인·모름/건너뜀이 표시되는지 본다.
3. 이야기를 천천히 읽고 완료를 누른 뒤 본문이 가려지는지, 연관 단어 학습 목록이 같은 블록에서 유지되는지 본다.
4. 격자의 칸을 선택/해제·제출하고 선 연결의 고정 칸·회전·완료 판정을 확인한다. 큰 글씨에서도 화면/버튼이 겹치지 않아야 한다.
5. 기존 CDT/녹음 → Mock 결과·가이드라인 → 혼합 프로그램 → 완료 결과를 확인한다. 모든 데이터는 한 회차에 나오지 않으므로 여러 회차와 개발용 유형 확인을 구분한다.
6. background·뒤로가기·빠른 중복 입력·앱 재실행을 확인한다. 중단은 오답에 합치지 않고 완전 종료 시 개인 수준이 초기화되어야 한다.

한국 고령자 표현·난이도 파일럿, 독립 한국어 검수, 팀 검사 풀과 중복 검사, 실제 기기 성능/사용성은 남아 있다. 훈련 숙련도 상승을 인지능력 향상이나 치매 예방 효과로 해석하지 않는다.
