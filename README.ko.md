# jig

<p align="center">
  <img src="resources/readme/jig-logo.png" width="160" alt="jig 프로젝트 로고: 두 시안 세룰리언 가이드가 서로 다른 입력을 하나의 앰버 결과로 정렬합니다">
</p>

<p align="center">
  <a href="https://github.com/0x0w1/jig/releases/latest"><img src="https://img.shields.io/github/v/release/0x0w1/jig?style=flat-square&amp;color=009BBF" alt="최신 릴리즈"></a>
  <a href="https://github.com/0x0w1/jig/blob/main/LICENSE"><img src="https://img.shields.io/github/license/0x0w1/jig?style=flat-square&amp;color=F2B134" alt="MIT 라이선스"></a>
  <a href="#빠른-시작"><img src="https://img.shields.io/badge/agents-Claude_Code%20%7C%20Codex%20%7C%20Antigravity-009BBF?style=flat-square" alt="지원 에이전트: Claude Code, Codex, Antigravity"></a>
</p>

**같은 자리에서, 매번 같게** — 지그는 작업물을 잡아 매번 같은 자리에서 잘리게 합니다. 이 지그는 저장소 운영 절차를 잡아 어느 프로젝트에서 어느 AI 에이전트 CLI를 쓰든 같은 절차가 돌게 합니다.

[English](README.md)

[빠른 시작](#빠른-시작) · [스킬](#스킬) · [문서](#문서) · [업데이트](#업데이트) · [License](#license)

## 프로젝트 소개

사이드 프로젝트마다 AI 에이전트(Claude Code, Codex, Antigravity CLI)를 쓰다 보면 브랜치 규칙·커밋 규칙·릴리즈 절차를 프로젝트마다·에이전트마다 다시 알려줘야 합니다. jig는 하나의 절차 원본을 어느 에이전트 환경에나 설치하고, 설치된 모든 곳을 최신 상태로 유지하며 진단합니다. 규칙 파일이 부탁만 할 수 있는 것을 jig는 등급으로 판정하고, 강제하고, 버전으로 배포합니다.

- `patch`/`minor`/`major`를 릴리즈마다 다시 정하지 않아도 됩니다
- force push가 명령 단계에서 실패하고 `main`은 정해진 두 경로로만 움직이니 규칙을 기억하고 있을 필요가 없습니다
- 명령 한 번으로 어느 저장소가 뒤처졌는지 확인하고 한꺼번에 올릴 수 있습니다

지원 대상: **Claude Code**(권장), **Codex**, **Antigravity CLI**

## 빠른 시작

![jig 빠른 시작: CLI 하나에 설치하고, jig-setup으로 프로필·버전 기준·브랜치 수렴·점검을 끝낸 뒤, jig-doctor로 확인하고, 이후 작업은 develop-task-flow와 github-release로 흘러갑니다](resources/readme/quick-start.svg)

준비물: git 저장소, 그리고 Antigravity는 `curl` 또는 `wget`. GitHub 연동까지 하려면 `gh` 로그인이 필요하지만 스킬 설치 자체에는 필요 없습니다.

### 1. 설치 — 쓰는 CLI 하나만

**Claude Code** — 세션 안에서 실행합니다. 플러그인 호스트가 설치·업데이트·삭제를 관리합니다.

```text
/plugin marketplace add 0x0w1/jig
/plugin install jig@jig
```

**Codex** — 터미널에서 실행합니다. 같은 플러그인을 user-global로 설치합니다.

```bash
codex plugin marketplace add 0x0w1/jig
codex plugin add jig@jig
```

**Antigravity CLI** — 저장소 루트에서 파일 installer를 실행합니다.

```bash
curl -fsSL https://raw.githubusercontent.com/0x0w1/jig/main/install.sh \
  | sh -s -- --target antigravity --scope project
```

옵션, 설치 위치, 스킬 네임스페이스, 제거는 [설치 가이드](docs/ko/installation.md)에 있습니다.

### 2. 저장소에 연결

에이전트 세션에서 `jig-setup`을 실행합니다. Claude Code는 `/jig:jig-setup`, Codex는 `jig:jig-setup`, Antigravity는 `jig-setup`입니다.

한 번 실행으로 네 가지가 끝납니다.

1. 이 저장소가 쓸 GitHub 프로필 선택·검증 (전역 active 계정은 건드리지 않음)
2. 버전 판정 기준을 정해 `.jig/versioning.md`에 기록
3. `github-sync`로 `main`·`develop` 브랜치 수렴, branch protection은 물어보고 적용 (public 저장소는 무료, private은 유료 플랜에서만 가능한 선택 기능)
4. `jig-doctor`로 설치 상태 점검

`github-sync`는 agent가 hook 코드를 다시 작성하게 하지 않고 배포된 manager가 추적하는 pre-push guard 원본을 설치합니다. Codex와 Antigravity 파일 설치에서는 저장소에 `PreToolUse` 항목(`.codex/hooks.json` 또는 `.agents/hooks.json`)도 추가합니다. Codex에서는 `/hooks`에서 프로젝트 hook을 검토하고 신뢰할 수 있습니다. 프로젝트에서 jig를 제거하기 전에는 `github-sync` cleanup을 실행해 clone-local jig hook들을 제거하고 백업된 사용자 hook이 있으면 복원합니다.

### 3. 확인

`/jig:jig-doctor` (Codex는 `jig:jig-doctor`, Antigravity는 `jig-doctor`)를 실행하면 프로젝트와 사용자 범위에서 감지한 Claude Code, Codex, Antigravity 설치를 모두 read-only로 나열하고 각각의 버전, 선택 구성, drift, standalone provenance 상태를 보고합니다. 프로젝트 scope가 있으면 branch protection, GitHub 프로필, 기준 파일 상태도 함께 점검합니다. 고칠 것이 있으면 어느 스킬이 고치는지까지 알려줍니다.

이후로는 스킬 이름을 부르거나 하려는 일을 말하면 에이전트가 알아서 고릅니다.

## 스킬

jig는 일반 스킬 모음과 달리 세션 절차만 배포하지 않습니다. 브랜치 모델·branch protection·릴리즈 규율이라는 *저장소 상태*를 함께 수렴하고 설치 이후를 `jig-update`와 `jig-doctor`로 관리합니다. 하나의 절차 원본(`skills/`)을 각 CLI의 네이티브 형식으로 렌더링합니다 — Claude Code와 Codex는 같은 플러그인을 사용하고 Antigravity는 `jig-` prefix 스킬을 읽습니다. Antigravity는 [사용자 전역 플러그인](docs/ko/installation.md#네이티브-플러그인)으로도 설치할 수 있습니다.

| 스킬 | 역할 |
|---|---|
| `develop-task-flow` | 작업·등급 판정 후 `develop`에 squash merge |
| `hotfix-flow` | 릴리즈된 결함을 `develop` 작업보다 먼저 수정 |
| `github-release` | `develop`을 `main`으로 승격, 태그와 릴리즈 발행 |
| `github-sync` | 브랜치 수렴, 선택적 보호 설정, 로컬 `pre-push` 가드 |
| `jig-setup` | 저장소에 GitHub CLI 프로필 연결 |
| `jig-update` | 설치본을 최신 릴리즈로 갱신 |
| `jig-doctor` | 설치 상태 read-only 진단 |
| `repo-hygiene` | 브랜치·태그·잔여 파일 점검과 정리 |
| `conformance-audit` | 이력이 절차를 따랐는지 검사, CI 게이트 가능 |
| `readme` | README 생성, 기존 README는 코드와 대조해 수정 |
| `version-rubric` | `patch`/`minor`/`major` 기준을 `.jig/versioning.md`에 확정 |
| `rubric-scan` | 프로젝트 유형 판정 후 맞는 기준 추천 |

`readme` 스킬은 모든 저장소에 같은 README 구조를 강요하지 않습니다. 그 저장소의 언어, section 순서, 상세 문서 경계, 작성 관습을 `.jig/readme.md`에 기록하고 README를 생성하거나 검토할 때 그 규약을 따릅니다. 규약이 없으면 초안을 제안하고 사용자가 수락한 뒤에만 기록합니다. 전체 흐름은 [README 스킬 가이드](docs/ko/skills/readme.md)에 있습니다.

jig 운영 모델을 채택한 저장소의 병합 방식은 **solo-cli 하나**입니다. 반영이 승인되면 작업 브랜치를 로컬에서 `develop`에 squash merge하고 PR 없이 직접 push합니다. 실행은 현재 요청과 명시적으로 승인된 저장소 정책을 따르며, 로컬 작업 제한이 우선합니다. jig 설치만으로 병합·푸시가 승인되지는 않습니다. 자세한 내용은 [실행 범위](docs/ko/skills/develop-task-flow.md#실행-범위)를 참고하세요.

`main`은 두 경로로만 움직입니다 — 릴리즈의 `develop:main` fast-forward, 그리고 릴리즈된 결함을 `develop` 대기열보다 먼저 내보낼 때의 `hotfix/<slug>:main`입니다. 두 겹의 가드 — git `pre-push` hook과 각 CLI의 `PreToolUse` hook — 모두 이 둘만 허용하고 나머지는 거부합니다.

스킬 본문과 기준 카탈로그는 영어로 씁니다. 반대로 스킬이 **만들어 내는 것**(보고서, 커밋 본문, 릴리즈 노트, README)은 그 저장소가 이미 쓰는 언어를 따릅니다.

## 문서

영문 가이드는 `docs/en/`, 대응하는 국문 가이드는 `docs/ko/`에 있습니다. 스킬 payload로 배포되는 rubric catalog는 영문만 제공합니다.

- [문서 홈](docs/ko/index.md): 모든 국문 가이드와 스킬 문서 진입점입니다.
- [스킬 가이드](docs/ko/skills/index.md): 모든 `SKILL.md`의 상세 workflow, 안전 경계, 다이어그램입니다.
- [설치 가이드](docs/ko/installation.md): CLI별 설치 위치, installer 옵션, 스킬 네임스페이스, 제거 방법입니다.
- [버전 판정 기준](docs/ko/version-rubric.md): 설치된 프로젝트가 자기 기준으로 `patch`/`minor`/`major`를 가르는 방법과 `.jig/versioning.md` 파일 계약입니다.
- [프로젝트 유형별 기준 카탈로그](skills/version-rubric/rubrics/INDEX.md): 기준 초안 17종과 `rubric-scan`이 쓰는 탐지 신호표입니다. 영어로 쓰여 있습니다.
- [버전 정책](docs/ko/versioning.md): jig 자신의 판정 기준 해설입니다. 규범 원본은 `.jig/versioning.md`입니다. 호환되는 스킬 개선은 `minor`, 계약 파괴나 수동 전환은 `major`로 구분합니다.
- [GitHub Repository Settings](docs/ko/github-repository-settings.md): installer가 적용하는 GitHub 설정과 선택 기능인 branch protection을 정하는 방식입니다.

## 업데이트

`jig-update` 스킬을 실행합니다. 현재 프로젝트와 사용자 범위에서 Claude Code, Codex, Antigravity용 jig 설치를 모두 찾고 어느 에이전트에서 실행했는지와 관계없이 발견된 설치본을 함께 갱신합니다. Claude Code는 플러그인 scope뿐 아니라 `.claude/skills`와 `~/.claude/skills`에 이미 존재하는 standalone 설치도 포함합니다. 각 target의 선택 스킬 구성을 보존하고 사이 릴리즈 노트를 요약한 뒤 `github-sync`로 저장소 설정까지 수렴합니다.

```text
/jig:jig-update
```

직접 하려면 각 CLI가 제공하는 방법을 씁니다. Claude Code는 플러그인 호스트가 업데이트를 담당합니다.

```text
/plugin marketplace update jig
/reload-plugins
```

Codex도 플러그인 호스트가 담당합니다.

```bash
codex plugin marketplace upgrade jig
codex plugin add jig@jig
```

Antigravity는 설치 명령을 그대로 다시 실행합니다. installer는 멱등이라 바뀐 파일만 갱신하고 `.bak`으로 백업합니다.

기존 Claude Code standalone jig 스킬은 `jig-update`로만 갱신합니다. `.claude/skills`를 수정하기 전에 스킬별 jig provenance를 확인하고 소유한 스킬 디렉터리 밖으로 나가는 payload 경로나 symlink를 거부하며 이미 설치된 디렉터리 구성과 버전을 `.jig-installation`에 기록합니다. 전체 payload를 먼저 내려받고 바뀌는 파일을 `.bak`으로 백업하며, 적용 중 하나라도 실패하면 설치본을 이전 상태로 되돌립니다.

## License

이 프로젝트는 MIT 라이선스 조건에 따라 사용이 허가됩니다.
