"""AI API를 한 번 호출하고 상태 코드와 응답 본문 원문을 그대로 출력한다.

키는 환경변수 AI_API_KEY에서만 읽는다. 코드, 파일, 명령어 인자에는 적지 않는다.
Python 3.10 이상, 표준 라이브러리만 사용한다.
"""
import json
import os
import sys
import urllib.error
import urllib.request

MODEL = "gemini-3.1-flash-lite"
BASE_URL = os.environ.get("AI_BASE_URL", "https://generativelanguage.googleapis.com/v1beta")
PROMPT = "클라우드 서버에서 처음 실행한 프로그램이라고 생각하고, 한 문장으로 자기소개를 써 주세요."


def main() -> int:
    key = os.environ.get("AI_API_KEY", "")
    if not key:
        print("[오류] AI_API_KEY 환경변수가 설정되지 않았습니다.")
        return 2

    request = urllib.request.Request(
        f"{BASE_URL}/models/{MODEL}:generateContent",
        data=json.dumps({"contents": [{"parts": [{"text": PROMPT}]}]}).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "User-Agent": "cloud-ai-workspace/1.0",
            # 주소(URL)에 넣으면 접속 기록에 남을 수 있어 헤더로 보낸다.
            "x-goog-api-key": key,
        },
        method="POST",
    )
    print(f"[모델] {MODEL}")
    print(f"[요청] {PROMPT}")
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            status, body = response.status, response.read()
    except urllib.error.HTTPError as error:  # 400, 401, 403, 429 등
        status, body = error.code, error.read()
    except OSError as error:  # 연결 실패, 타임아웃
        print(f"[오류] 응답을 받지 못했습니다: {error}")
        return 1

    print(f"[상태 코드] {status}")
    print("[응답 본문 원문]")
    # 만일 서비스가 키를 되돌려 보내더라도 화면과 기록에는 남기지 않는다.
    print(body.decode("utf-8", "replace").replace(key, "***"))
    return 0 if status == 200 else 1


if __name__ == "__main__":
    sys.exit(main())
