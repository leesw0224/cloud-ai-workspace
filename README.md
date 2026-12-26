# 클라우드에 내 작업 공간 만들고 AI 붙여 보기

AWS 서울 리전에 시험용 서버 한 대를 만들어 웹 서버와 AI API 호출을 확인하고, 만든 자원을 모두 삭제한 기록이다.

| 문서 | 내용 |
|---|---|
| [docs/run-log.md](docs/run-log.md) | IAM 사용자, 인스턴스와 SSH 접속, HTTP 200, AI API 응답 원문, 보너스(껐다 켜기) |
| [docs/cleanup-checklist.md](docs/cleanup-checklist.md) | 자원 목록, 과금 시점, 삭제 후 재조회, CloudTrail 이벤트 2건 |
| [docs/troubleshooting.md](docs/troubleshooting.md) | 오류 메시지와 조치 |

## 결과 요약

| 확인한 것 | 결과 |
|---|---|
| 작업 사용자 | `arn:aws:iam::277611628030:user/practice-user` |
| 인스턴스 | `i-03342cf2c9847b1d1`, t3.micro, Ubuntu 26.04 LTS |
| 웹 서버 | Nginx, 인스턴스 안에서 `HTTP/1.1 200 OK` |
| AI API | Gemini `gemini-3.1-flash-lite`, 상태 코드 200 |
| 정리 | 인스턴스 `terminated`, 볼륨 0개, 키페어 0개, 만든 보안 그룹 없음 |

## 과제 목표와 설명 위치

| 목표 | 위치 |
|---|---|
| IAM 사용자로 접근하고 리전 지정 | 실행 기록 1 |
| 인스턴스 생성과 키페어 접속 | 실행 기록 2 |
| 웹 서버 실행과 응답 확인 | 실행 기록 3 |
| AI API 호출과 환경변수로 키 관리 | 실행 기록 4 |
| 자원 추적, 정리, 과금 시점 | 체크리스트 1~6 |
| 오류 메시지로 원인 좁히기 | 오류 및 조치 기록 |

## 실행에 쓴 파일

| 파일 | 실행한 곳 | 하는 일 |
|---|---|---|
| `cloud.sh` | AWS CloudShell | 사용자 확인, 자원 조회, 껐다 켜기, 삭제, CloudTrail 조회 |
| `pc.ps1` | 내 PC(Windows) | 키 파일 권한 제한, SSH 접속, 외부 접속 확인, 키 파일 삭제 |
| `server.sh` | EC2 인스턴스 | Nginx 설치와 확인, AI 호출, 상태 기록 |
| `call_once.py` | EC2 인스턴스 | AI API를 한 번 호출하고 상태 코드와 본문 원문 출력 |

스크립트와 문서(이유 설명 포함)는 AI의 도움을 받아 작성했다. 모든 명령은 내 AWS 계정과 PC에서 직접 실행했고, 기록의 출력은 그때 나온 원문이다.

API 키, 비밀번호, 키 파일은 저장소에 없다.
