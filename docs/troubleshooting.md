# 오류 및 조치 기록

오류마다 **메시지 원문 → 원인 → 조치 → 확인**을 한 묶음으로 적었다. 1~4번은 실습 중 실제로 겪은 문제이고, 5~8번은 동작을 확인하려고 실패할 것을 알고 실행한 것이다.

## 1. AI API 호출이 401로 실패함

**메시지 원문** (2026-12-26 15:58 KST에 시작한 실행, [`call_once.py`](../call_once.py))

```text
## 4. AI API 호출

$ python3 call_once.py
[모델] gemini-3.1-flash-lite
[요청] 클라우드 서버에서 처음 실행한 프로그램이라고 생각하고, 한 문장으로 자기소개를 써 주세요.
[상태 코드] 401
[응답 본문 원문]
{
  "error": {
    "code": 401,
    "message": "API key not valid. Please pass a valid API key.",
    "status": "UNAUTHENTICATED",
    "details": [
      {
        "@type": "type.googleapis.com/google.rpc.ErrorInfo",
        "reason": "ACCESS_TOKEN_TYPE_UNSUPPORTED",
        "metadata": {
          "service": "generativelanguage.googleapis.com",
          "method": "google.ai.generativelanguage.v1beta.GenerativeService.GenerateContent"
        }
      }
    ]
  }
}

(종료 코드 1)
```

- **원인 좁히기:** 응답이 왔으니 네트워크나 타임아웃 문제는 아니다. 401은 인증 문제이고 메시지도 `API key not valid`라서, 입력한 키 값을 의심했다. 일부러 넣은 `wrong-key`는 400 `API_KEY_INVALID`였는데 이번에는 401 `ACCESS_TOKEN_TYPE_UNSUPPORTED`로 달랐다. 처음에 정확히 무엇을 붙여 넣었는지는 화면에 보이지 않아 확인하지 못했다.
- **조치:** 코드는 바꾸지 않았다. AI Studio에서 키 옆의 복사 아이콘으로 다시 복사하고, 클립보드 값의 길이와 공백을 확인한 뒤 다시 실행했다.
- **확인:** 16:00에 다시 실행해 `[상태 코드] 200`을 받았다([실행 기록 4-1](run-log.md)). 코드와 모델이 그대로인데 성공했으므로 원인은 처음 입력한 값이었다고 판단했다.

## 2. IAM 사용자가 아니라 루트로 실행함

**메시지 원문** (CloudShell)

```text
~ $ aws sts get-caller-identity
{
    "UserId": "277611628030",
    "Account": "277611628030",
    "Arn": "arn:aws:iam::277611628030:root"
}
```

- **원인:** 오류는 아니지만 `Arn`이 `:root`로 끝난다. IAM 사용자를 만든 뒤 로그아웃하지 않고 루트로 CloudShell을 열었다.
- **조치:** 루트에서 로그아웃하고 IAM 사용자 로그인 주소에서 `practice-user`로 다시 로그인했다.
- **확인:** 같은 명령의 결과가 `arn:aws:iam::277611628030:user/practice-user`로 바뀌었다([실행 기록 1](run-log.md)). 자원은 그 뒤에 만들었고, CloudTrail에도 생성한 사용자가 `practice-user`로 남았다.

## 3. 콘솔 홈의 비용 칸에 "액세스 거부됨"이 나옴

**메시지 원문** (`practice-user`로 로그인한 콘솔 홈의 "비용 및 사용량")

```text
이번 달       액세스 거부됨
예상 월말     액세스 거부됨
비용 세부 내역 액세스 거부됨
절감 기회     액세스 거부됨
```

- **원인:** `practice-user`에 EC2, CloudShell, CloudTrail 조회 권한만 주고 비용 조회 권한은 주지 않았기 때문으로 판단했다.
- **조치:** 실습에 필요 없는 권한이라 추가하지 않았다.
- **확인:** 이 상태에서도 서버 생성, 삭제, CloudTrail 조회가 모두 됐다.

같은 화면에서 리전이 `유럽(스톡홀름)`으로 열려 있어서, 자원을 만들기 전에 `아시아 태평양(서울)`로 바꿨다.

## 4. 내 PC의 키 파일이 삭제되지 않음

**메시지 원문** (`pc.ps1 cleanup`의 기록. `True`는 파일이 아직 있다는 뜻)

```text
# 실행 시각: 2026-12-26 16:10:19
> Remove-Item practice-key.pem
> Test-Path practice-key.pem
True
# 실행 시각: 2026-12-26 16:27:33
> Remove-Item practice-key.pem
> Test-Path practice-key.pem
True
# 실행 시각: 2026-12-26 16:29:01
> icacls practice-key.pem /grant:r "나:F"   (삭제 권한 다시 주기)
처리된 파일: C:\Users\user\.ssh\practice-key.pem
1 파일을 처리했으며 0 파일은 처리하지 못했습니다.
> Remove-Item practice-key.pem
> Test-Path practice-key.pem
False
```

- **원인:** 접속하기 전에 키 파일을 내 계정의 읽기 권한 `(R)`만 남기고 잠갔다([실행 기록 2-3](run-log.md)). 삭제 권한이 없어서 지워지지 않은 것으로 판단했다. 당시 스크립트가 `Remove-Item`의 오류 메시지를 기록하지 않아 메시지 원문은 남아 있지 않다.
- **조치:** 내 계정에 모든 권한 `(F)`를 준 뒤 다시 삭제했다. `pc.ps1`의 `cleanup`도 권한을 먼저 바꾸고 오류를 기록하도록 고쳤다. 고친 스크립트는 실제 Windows에서 다시 실행하지 않았다.
- **확인:** 16:29에 `Test-Path` 결과가 `False`로 바뀌었다.

## 5. 웹 서버 설치 전 연결 실패 (예상한 실패)

```text
$ curl -sS -I http://localhost
curl: (7) Failed to connect to localhost port 80 after 0 ms: Could not connect to server
(종료 코드 7)
```

- **원인:** 80번 포트에서 응답할 프로그램이 아직 없다.
- **조치:** `sudo apt-get install -y nginx`로 설치하고 `sudo systemctl enable --now nginx`로 실행했다.
- **확인:** 같은 `curl` 명령이 `HTTP/1.1 200 OK`를 돌려줬다([실행 기록 3](run-log.md)).

## 6. 내 PC에서 공인 IP로 접속하면 시간 초과 (예상한 실패)

```text
# 실행 시각: 2026-12-26 15:57:35
> curl.exe -sS -I --max-time 10 http://54.117.128.189   (보안 그룹이 80번을 막으므로 실패하는 것이 정상)
curl: (28) Connection timed out after 10011 milliseconds
(종료 코드 28)
```

- **원인:** 보안 그룹이 22번만 허용해서 80번 요청이 막혔다. 5번의 `Failed to connect`는 바로 거절된 것이고, 이번 `timed out`은 응답이 아예 오지 않은 것이라 서로 다르다. 서버 안에서는 200이 나왔으므로 Nginx 문제가 아니다.
- **조치:** 이번 미션은 인스턴스 안에서만 확인하면 되므로 80번을 열지 않았다.
- **확인:** SSH(22번) 접속은 계속 됐다. 80번을 열었을 때의 외부 접속은 시험하지 않았다.

## 7. 키가 없거나 틀렸을 때 (예상한 실패)

```text
$ python3 call_once.py
[오류] AI_API_KEY 환경변수가 설정되지 않았습니다.
(종료 코드 2)

## 2. 일부러 틀린 키로 호출 (실패하는 것이 정상)

$ AI_API_KEY=wrong-key python3 call_once.py
[모델] gemini-3.1-flash-lite
[요청] 클라우드 서버에서 처음 실행한 프로그램이라고 생각하고, 한 문장으로 자기소개를 써 주세요.
[상태 코드] 400
[응답 본문 원문]
{
  "error": {
    "code": 400,
    "message": "API key not valid. Please pass a valid API key.",
    "status": "INVALID_ARGUMENT",
    "details": [
      {
        "@type": "type.googleapis.com/google.rpc.ErrorInfo",
        "reason": "API_KEY_INVALID",
        "domain": "googleapis.com",
        "metadata": {
          "service": "generativelanguage.googleapis.com"
        }
      },
      {
        "@type": "type.googleapis.com/google.rpc.LocalizedMessage",
        "locale": "en-US",
        "message": "API key not valid. Please pass a valid API key."
      }
    ]
  }
}
```

- **원인:** 첫 번째는 환경변수가 없어 요청을 보내지 않고 멈춘 것이고, 두 번째는 없는 키라 서버가 400으로 거절한 것이다.
- **조치:** `read -rs AI_API_KEY && export AI_API_KEY`로 실제 키를 설정했다.
- **확인:** `printenv | grep -c AI_API_KEY`가 `1`이고 호출이 200으로 성공했다.

## 8. 서버를 껐다 켠 뒤 파일이 없음 (예상한 실패)

```text
$ cat /dev/shm/memo.txt
cat: /dev/shm/memo.txt: No such file or directory
(종료 코드 1)
```

- **원인:** `/dev/shm`은 디스크가 아니라 메모리라서 서버를 끄면 비워진다.
- **조치:** 남겨야 할 내용은 디스크(`~/memo.txt`)에 적는다.
- **확인:** 다시 켠 뒤에도 `~/memo.txt`는 `디스크에 적은 메모`로 남아 있었다([실행 기록 5](run-log.md)).
