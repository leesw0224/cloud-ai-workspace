#!/usr/bin/env bash
# EC2 인스턴스 안에서 실행한다. 사용법: bash server.sh web|ai|before|after
# 실행한 명령어와 출력이 ~/log-<이름>.txt에 그대로 저장된다.
set -u
cd "$HOME" || exit 1

run() { printf '\n$ %s\n' "$*"; "$@"; local code=$?; [ $code -eq 0 ] || echo "(종료 코드 $code)"; return $code; }

meta() {
  local token
  token=$(curl -s --max-time 5 -X PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60')
  curl -s --max-time 5 -H "X-aws-ec2-metadata-token: $token" "http://169.254.169.254/latest/meta-data/$1"
}

whereami() {
  echo "# 실행 시각: $(TZ=Asia/Seoul date '+%Y-%m-%d %H:%M:%S KST')"
  run hostname
  run whoami
  echo; echo "인스턴스 ID: $(meta instance-id)"
}

web() {
  whereami
  run grep PRETTY_NAME /etc/os-release
  run python3 --version
  echo; echo "## 1. 웹 서버를 설치하기 전 확인 (실패하는 것이 정상)"
  run curl -sS -I http://localhost
  echo; echo "## 2. Nginx 설치 (설치 출력은 길어서 마지막 3줄만 남김)"
  cloud-init status --wait >/dev/null 2>&1
  echo; echo '$ sudo apt-get update && sudo apt-get install -y nginx'
  { sudo apt-get -o DPkg::Lock::Timeout=300 update &&
    sudo DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get -o DPkg::Lock::Timeout=300 install -y nginx; } >install.txt 2>&1
  local code=$?
  tail -n 3 install.txt
  [ $code -eq 0 ] || { echo "설치 실패(종료 코드 $code)"; tail -n 20 install.txt; return 1; }
  echo; echo "## 3. 페이지 만들기와 실행"
  printf '%s\n' '<!doctype html><meta charset="utf-8"><title>practice</title><h1>내 첫 클라우드 서버</h1>' > index.html
  run sudo cp index.html /var/www/html/index.html
  run sudo systemctl enable --now nginx
  run systemctl is-active nginx
  echo; echo "## 4. 인스턴스 안에서 응답 확인"
  run curl -sS -I http://localhost
  run curl -sS http://localhost
}

ai() {
  whereami
  echo; echo "## 1. 키를 설정하기 전 (실패하는 것이 정상)"
  run python3 call_once.py
  echo; echo "## 2. 일부러 틀린 키로 호출 (실패하는 것이 정상)"
  printf '\n$ AI_API_KEY=wrong-key python3 call_once.py\n'
  AI_API_KEY=wrong-key python3 call_once.py
  echo; echo "## 3. 진짜 키를 환경변수로 설정"
  echo '$ read -rs AI_API_KEY && export AI_API_KEY'
  echo ">>> API 키를 붙여 넣고 Enter를 누르세요. 화면에는 아무것도 보이지 않습니다."
  IFS= read -rs AI_API_KEY </dev/tty
  AI_API_KEY=$(printf '%s' "$AI_API_KEY" | tr -d '[:space:]')
  [ -n "$AI_API_KEY" ] || { echo "키가 입력되지 않았습니다. 다시 실행하세요."; return 1; }
  export AI_API_KEY
  printf '\n$ printenv | grep -c AI_API_KEY\n'; printenv | grep -c '^AI_API_KEY='
  echo; echo "## 4. AI API 호출"
  run python3 call_once.py
  local code=$?
  echo; echo "## 5. 키 값이 남았는지 확인하고 제거"
  echo '$ grep -rlF (키 값) ~ | wc -l     # 홈 폴더와 셸 기록에서 키 값이 든 파일 수'
  grep -rlF -f <(printf '%s\n' "$AI_API_KEY") "$HOME" 2>/dev/null | wc -l
  echo; echo '$ unset AI_API_KEY; printenv | grep -c AI_API_KEY'
  unset AI_API_KEY; printenv | grep -c '^AI_API_KEY='
  return $code
}

state() {
  whereami
  echo "공인 IPv4: $(meta public-ipv4)"
  run uptime -s
  run cat "$HOME/memo.txt"
  run cat /dev/shm/memo.txt
  run systemctl is-active nginx
  run curl -sS -I http://localhost
}
before() { echo "디스크에 적은 메모" > "$HOME/memo.txt"; echo "메모리에 적은 메모" > /dev/shm/memo.txt; state; }
after() { state; }

case "${1:-}" in
  web|ai|before|after) "$1" 2>&1 | tee "log-$1.txt"; exit "${PIPESTATUS[0]}" ;;
  *) echo "사용법: bash server.sh web|ai|before|after"; exit 2 ;;
esac
