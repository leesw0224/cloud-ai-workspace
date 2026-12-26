# 클라우드 인스턴스 및 AI API 실행 기록

- 실습일: 2026-12-26, 리전: 아시아 태평양(서울) `ap-northeast-2`
- 요금 플랜: AWS 무료 플랜(Free plan). 루트 사용자에는 가상 MFA 디바이스(`my-phone`)를 등록했다.
- 코드 블록은 실행한 명령어와 출력의 원문이다. 두 가지만 가렸다: 내 집 IP의 마지막 자리(`222.97.2.xxx`)와 내 PC 이름(`<내PC이름>`).
- AWS CLI가 출력한 시각(`+00:00`)과 서버의 `uptime` 시각은 UTC이고, 한국 시각은 여기에 9시간을 더한다.
- 명령어는 저장소의 `cloud.sh`(CloudShell), `pc.ps1`(내 PC), `server.sh`(인스턴스 안)에 모아 실행했다. `$ ` 또는 `> `로 시작하는 줄이 실제로 실행된 명령어다.

## 1. 실습용 IAM 사용자로 접속

콘솔 오른쪽 위에 표시된 글자: `suwon-practice (277611628030)`, `practice-user`, `아시아 태평양(서울)`

IAM 사용자 `practice-user`를 만들고 `AmazonEC2FullAccess`, `AWSCloudShellFullAccess`, `AWSCloudTrail_ReadOnlyAccess` 정책을 연결했다. EC2 생성과 삭제, CloudShell 실행, CloudTrail 조회가 모두 이 사용자로 성공했다.

```text
# 실행 시각: 2026-12-26 15:54:47 KST / 리전: ap-northeast-2

$ aws sts get-caller-identity
{
    "UserId": "AIDAUBIXRIX7AZGTSOXJH",
    "Account": "277611628030",
    "Arn": "arn:aws:iam::277611628030:user/practice-user"
}
```

`Arn`이 `:root`가 아니라 `:user/practice-user`로 끝나므로 루트가 아닌 IAM 사용자로 작업 중이다.

**루트 대신 IAM 사용자를 쓴 이유**

루트는 결제와 계정 해지까지 할 수 있어서 비밀번호가 새거나 실수했을 때 피해가 가장 크다. `practice-user`에는 실습에 필요한 권한 3가지만 주었기 때문에 문제가 생겨도 영향이 그 범위로 줄어든다. 실제로 비용 화면은 이 사용자에게 "액세스 거부됨"으로 막혀 있었다. 또 CloudTrail에 누가 작업했는지 `practice-user`라는 이름으로 남는다.

## 2. 인스턴스 생성과 키 접속

### 2-1. 고른 값

| 항목 | 값 |
|---|---|
| 이름 | `practice-server` |
| 인스턴스 ID | `i-03342cf2c9847b1d1` |
| 유형 | `t3.micro`, CPU 크레딧 `standard` |
| 운영체제 | Ubuntu Server 26.04 LTS (x86, `ami-061e01452fc3cd145`) |
| 스토리지 | gp3 8GiB |
| 생성 시각 | 2026-12-26 06:51:56 UTC (15:51:56 KST) |

T3는 기본값이 `unlimited`라 CPU를 많이 쓰면 추가 요금이 생길 수 있어서 `standard`로 바꿨다.

**Ubuntu와 Nginx를 고른 이유**

Ubuntu LTS는 오래 지원되는 버전이고, Python 3.14.4가 들어 있어서 과제 조건인 3.10 이상을 따로 설치하지 않아도 됐다(Amazon Linux 2023은 기본이 3.9라 추가 설치가 필요하다). Nginx는 `apt-get` 명령 하나로 설치할 수 있고, HTML 파일 한 장을 보여 주는 이번 용도에 충분하다. Apache로도 같은 실습을 할 수 있다.

이 선택 때문에 접속 계정은 `ubuntu`(Amazon Linux라면 `ec2-user`), 설치 명령은 `apt-get install nginx`(Amazon Linux라면 `dnf`), 웹 페이지 위치는 `/var/www/html`이 됐다.

### 2-2. 만든 자원과 SSH 허용 범위

```text
# 실행 시각: 2026-12-26 15:54:48 KST / 리전: ap-northeast-2

$ aws ec2 describe-instances --instance-ids i-03342cf2c9847b1d1 --output table --query Reservations[].Instances[].{ID:InstanceId,Type:InstanceType,State:State.Name,Launch:LaunchTime,PublicIPv4:PublicIpAddress,Key:KeyName}
---------------------------------------------
|             DescribeInstances             |
+-------------+-----------------------------+
|  ID         |  i-03342cf2c9847b1d1        |
|  Key        |  practice-key               |
|  Launch     |  2026-12-26T06:51:56+00:00  |
|  PublicIPv4 |  54.117.128.189             |
|  State      |  running                    |
|  Type       |  t3.micro                   |
+-------------+-----------------------------+

$ aws ec2 describe-instance-credit-specifications --instance-ids i-03342cf2c9847b1d1 --output table
-----------------------------------------
| DescribeInstanceCreditSpecifications  |
+---------------------------------------+
||    InstanceCreditSpecifications     ||
|+-------------+-----------------------+|
|| CpuCredits  |      InstanceId       ||
|+-------------+-----------------------+|
||  standard   |  i-03342cf2c9847b1d1  ||
|+-------------+-----------------------+|

$ aws ec2 describe-volumes --volume-ids vol-02c1a3e0a8e263d0f --output table --query Volumes[].{ID:VolumeId,GiB:Size,Type:VolumeType,Created:CreateTime,State:State}
-------------------------------------------------
|                DescribeVolumes                |
+---------+-------------------------------------+
|  Created|  2026-12-26T06:51:57.633000+00:00   |
|  GiB    |  8                                  |
|  ID     |  vol-02c1a3e0a8e263d0f              |
|  State  |  in-use                             |
|  Type   |  gp3                                |
+---------+-------------------------------------+

$ aws ec2 describe-key-pairs --key-names practice-key --output table --query KeyPairs[].{ID:KeyPairId,Name:KeyName,Created:CreateTime}
-------------------------------------------------------------------------------
|                              DescribeKeyPairs                               |
+-----------------------------------+-------------------------+---------------+
|              Created              |           ID            |     Name      |
+-----------------------------------+-------------------------+---------------+
|  2026-12-26T06:49:09.324000+00:00 |  key-0ea16caa01d25801e  |  practice-key |
+-----------------------------------+-------------------------+---------------+

$ aws ec2 describe-security-groups --group-ids sg-09a02dd8367179041 --output json --query SecurityGroups[].{ID:GroupId,Name:GroupName,Inbound:IpPermissions[].{Protocol:IpProtocol,From:FromPort,To:ToPort,Source:IpRanges[].CidrIp,SourceV6:Ipv6Ranges[].CidrIpv6}}
[
    {
        "ID": "sg-09a02dd8367179041",
        "Name": "launch-wizard-1",
        "Inbound": [
            {
                "Protocol": "tcp",
                "From": 22,
                "To": 22,
                "Source": [
                    "222.97.2.xxx/32"
                ],
                "SourceV6": []
            }
        ]
    }
]
```

인바운드 규칙은 `22/tcp` 하나이고, 출처는 `/32`, 즉 내 IP 주소 한 개뿐이다. `0.0.0.0/0`으로 열지 않았다.

### 2-3. 키페어

| 항목 | 내용 |
|---|---|
| 이름 / ID | `practice-key` / `key-0ea16caa01d25801e` |
| 생성 시각 | 2026-12-26 06:49:09 UTC (15:49:09 KST) |
| 보관 위치 | 내 PC의 `C:\Users\user\.ssh\practice-key.pem` (저장소에는 넣지 않음, `.gitignore`에 `*.pem` 등록) |

- AWS에는 공개 키만 남고 프라이빗 키는 만들 때 한 번만 내려받을 수 있다.
- **잃어버리면** 다시 다운로드하거나 복구할 수 없고, 그 키로는 서버에 SSH 접속을 못 한다. 이번 같은 실습 서버라면 새 키페어로 서버를 다시 만드는 것이 가장 간단하다.
- **유출되면** 그 파일을 가진 사람이 서버에 들어올 수 있다. 그래서 파일 권한과 보안 그룹의 허용 IP를 함께 제한했다.

접속 전에 키 파일을 나만 읽을 수 있게 바꿨다. Windows라서 `chmod 400` 대신 `icacls`를 썼다. 처음에는 다른 사용자와 그룹도 읽을 수 있었지만, 바꾼 뒤에는 내 계정의 읽기 권한 `(R)`만 남았다.

```text
# 실행 시각: 2026-12-26 15:57:00
> icacls practice-key.pem   (권한을 바꾸기 전)
C:\Users\user\.ssh\practice-key.pem <내PC이름>\CodexSandboxUsers:(I)(RX)
                                    NT AUTHORITY\SYSTEM:(I)(F)
                                    BUILTIN\Administrators:(I)(F)
                                    <내PC이름>\user:(I)(F)

1 파일을 처리했으며 0 파일은 처리하지 못했습니다.
> icacls practice-key.pem /inheritance:r /grant:r "나:R"
처리된 파일: C:\Users\user\.ssh\practice-key.pem
1 파일을 처리했으며 0 파일은 처리하지 못했습니다.
> icacls practice-key.pem   (바꾼 뒤: 나만 읽기)
C:\Users\user\.ssh\practice-key.pem <내PC이름>\user:(R)

1 파일을 처리했으며 0 파일은 처리하지 못했습니다.
```

### 2-4. SSH 접속과 확인

내 PC에서 실행한 접속 명령:

```powershell
ssh -t -i practice-key.pem -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15 ubuntu@54.117.128.189 "bash server.sh web"
```

접속한 뒤 인스턴스 안에서 나온 출력:

```text
# 실행 시각: 2026-12-26 15:57:06 KST

$ hostname
ip-172-31-46-186

$ whoami
ubuntu

인스턴스 ID: i-03342cf2c9847b1d1

$ grep PRETTY_NAME /etc/os-release
PRETTY_NAME="Ubuntu 26.04.1 LTS"

$ python3 --version
Python 3.14.4
```

인스턴스 ID는 서버가 자기 정보를 알려 주는 메타데이터 주소(IMDSv2)에서 읽었고, 2-2의 ID와 같다.

## 3. 웹 서버와 HTTP 200 응답

```text
## 1. 웹 서버를 설치하기 전 확인 (실패하는 것이 정상)

$ curl -sS -I http://localhost
curl: (7) Failed to connect to localhost port 80 after 0 ms: Could not connect to server
(종료 코드 7)

## 2. Nginx 설치 (설치 출력은 길어서 마지막 3줄만 남김)

$ sudo apt-get update && sudo apt-get install -y nginx
No user sessions are running outdated binaries.

No VM guests are running outdated hypervisor (qemu) binaries on this host.

## 3. 페이지 만들기와 실행

$ sudo cp index.html /var/www/html/index.html

$ sudo systemctl enable --now nginx
Synchronizing state of nginx.service with SysV service script with /usr/lib/systemd/systemd-sysv-install.
Executing: /usr/lib/systemd/systemd-sysv-install enable nginx

$ systemctl is-active nginx
active

## 4. 인스턴스 안에서 응답 확인

$ curl -sS -I http://localhost
HTTP/1.1 200 OK
Server: nginx/1.28.3 (Ubuntu)
Date: Sat, 26 Dec 2026 06:57:33 GMT
Content-Type: text/html
Content-Length: 97
Last-Modified: Sat, 26 Dec 2026 06:57:32 GMT
Connection: keep-alive
ETag: "6b2f655c-61"
Accept-Ranges: bytes


$ curl -sS http://localhost
<!doctype html><meta charset="utf-8"><title>practice</title><h1>내 첫 클라우드 서버</h1>
```

상태줄은 `HTTP/1.1 200 OK`, 서버는 `nginx/1.28.3 (Ubuntu)`이다.

### 200 응답으로 확인한 것과 확인하지 못한 것

| 구분 | 내용 | 근거 |
|---|---|---|
| 확인함 | Nginx가 실행 중이고 80번 포트에서 응답한다 | `active`, `HTTP/1.1 200 OK` |
| 확인함 | 내가 만든 페이지가 나온다 | 본문의 `내 첫 클라우드 서버` |
| 확인함 | 인터넷에서는 접속되지 않는다 | 아래 외부 접속 시간 초과 |
| 확인 못 함 | 80번을 열었을 때 외부에서 잘 보이는지 | 보안 그룹에서 80번을 열지 않았다 |
| 확인 못 함 | HTTPS, 여러 사람이 동시에 접속할 때의 동작 | 시험하지 않았다 |

`localhost`의 200은 서버가 자기 자신에게 물어본 결과라서 외부 공개까지 증명하지는 않는다. 내 PC에서 공인 IP로 요청하면 응답이 오지 않는다.

```text
# 실행 시각: 2026-12-26 15:57:35
> curl.exe -sS -I --max-time 10 http://54.117.128.189   (보안 그룹이 80번을 막으므로 실패하는 것이 정상)
curl: (28) Connection timed out after 10011 milliseconds
(종료 코드 28)
```

## 4. AI API 호출과 키 관리

- 서비스: Google Gemini API 무료 등급, 모델 `gemini-3.1-flash-lite` (결제 수단 등록 없이 키 발급)
- 데이터 사용 정책: [Gemini API 추가 약관](https://ai.google.dev/gemini-api/terms)에 따르면 무료 서비스에 보낸 내용과 응답은 Google의 제품과 기술 개선에 쓰일 수 있고 사람이 검토할 수도 있다. 그래서 개인정보가 없는 자기소개 요청 한 문장만 보냈다.
- 코드: [`call_once.py`](../call_once.py) (Python 표준 라이브러리만 사용)

### 4-1. 키를 환경변수로 설정하고 호출

```text
## 3. 진짜 키를 환경변수로 설정
$ read -rs AI_API_KEY && export AI_API_KEY
>>> API 키를 붙여 넣고 Enter를 누르세요. 화면에는 아무것도 보이지 않습니다.

$ printenv | grep -c AI_API_KEY
1

## 4. AI API 호출

$ python3 call_once.py
[모델] gemini-3.1-flash-lite
[요청] 클라우드 서버에서 처음 실행한 프로그램이라고 생각하고, 한 문장으로 자기소개를 써 주세요.
[상태 코드] 200
[응답 본문 원문]
{
  "candidates": [
    {
      "content": {
        "parts": [
          {
            "text": "방금 막 가상 환경의 낯선 공기를 마시며 깨어난, 당신의 명령을 기다리는 무한한 가능성의 첫 줄이 되겠습니다.",
            "thoughtSignature": "ErYBCrMBAVjVB3tB/rs4uGwT9P3DX5ARwEzDgL1mGNSFp/EfZiPCtaVn4Ei3sp/9CRL3tyuFfgwnUbNcFD3p3aoK4xlYxRElBa8eLBfRQp79HbRzFKTMa0i60PRfrLHkjffUCjr+zswJS7z4qEzpFgKBAgEbZ6EzYKvQiv5k5970pXk1/qFrCCRGDcQGqht0+j0xJhzm+nS0L1TmSB0vt9PmqQA4I+dcJyw7G6Un/dUJl9eqGOmXwhA="
          }
        ],
        "role": "model"
      },
      "finishReason": "STOP",
      "index": 0
    }
  ],
  "usageMetadata": {
    "promptTokenCount": 23,
    "candidatesTokenCount": 36,
    "totalTokenCount": 59,
    "promptTokensDetails": [
      {
        "modality": "TEXT",
        "tokenCount": 23
      }
    ],
    "serviceTier": "standard"
  },
  "modelVersion": "gemini-3.1-flash-lite",
  "responseId": "O2Yva6bBAZrZ2roPwbWI4AE"
}
```

- 상태 코드는 `200`, 실제 응답한 모델은 `gemini-3.1-flash-lite`, 사용량은 입력 23 + 출력 36 = 59토큰이다.
- 키 값은 `read -rs`로 받아 화면에 보이지 않는다. `printenv | grep -c` 결과 `1`은 키 값이 아니라 환경변수가 있다는 개수다.

### 4-2. 키를 어디서 읽고 어디로 샐 수 있나

키가 지나간 길: AI Studio에서 복사 → 내 PC 클립보드 → SSH 연결(암호화) → 인스턴스의 셸 환경변수 `AI_API_KEY` → `call_once.py`가 `os.environ`으로 읽음 → HTTPS 요청 헤더 `x-goog-api-key`

| 샐 수 있는 곳 | 이번에 한 방법 |
|---|---|
| 코드, GitHub 저장소 | 코드에는 환경변수 이름만 있다. `.env`, `*.pem`, `logs/`는 `.gitignore`에 넣었다 |
| 셸 기록(`~/.bash_history`) | `export AI_API_KEY=값`을 직접 치면 기록에 남을 수 있어서 `read -rs`로 입력했다 |
| `~/.bashrc` 같은 설정 파일 | 저장하지 않았다. 대신 다시 접속하면 키를 다시 입력해야 한다 |
| 주소(URL)와 접속 기록 | 키를 주소에 붙이지 않고 헤더로 보냈다 |
| 화면과 로그 | 응답에 키가 섞여 있으면 `***`로 바꿔 출력한다 |
| 실행 중인 프로세스의 환경변수 | 같은 사용자나 관리자는 볼 수 있다. 호출이 끝나면 바로 `unset`했다 |

### 4-3. 남은 키 값 확인과 제거

```text
## 5. 키 값이 남았는지 확인하고 제거
$ grep -rlF (키 값) ~ | wc -l     # 홈 폴더와 셸 기록에서 키 값이 든 파일 수
0

$ unset AI_API_KEY; printenv | grep -c AI_API_KEY
0
```

첫 번째 `0`은 홈 폴더(셸 기록 포함)에 키 값이 든 파일이 없다는 뜻이고, 두 번째 `0`은 환경변수도 지워졌다는 뜻이다. 서버 자체도 실습 뒤 삭제했다.

**키를 파일에 저장하지 않고 직접 입력한 이유**

파일에 적어 두면 GitHub에 함께 올라가거나 서버에 계속 남아 다른 사람이 쓸 수 있다. 환경변수는 그 실행이 끝나면 사라지고, `read -rs`로 입력하면 화면과 셸 기록에도 남지 않는다. 대신 실행할 때마다 다시 입력해야 하지만, 한 번만 호출하는 실습이라 불편보다 안전이 더 중요하다.

## 5. 보너스: 껐다 켜면 무엇이 남고 무엇이 사라지나

정리하기 전에 같은 인스턴스를 껐다가 켰다.

```text
# 실행 시각: 2026-12-26 16:03:59 KST / 리전: ap-northeast-2

$ aws ec2 describe-instances --instance-ids i-03342cf2c9847b1d1 --output table --query Reservations[].Instances[].{ID:InstanceId,Type:InstanceType,State:State.Name,Launch:LaunchTime,PublicIPv4:PublicIpAddress,Key:KeyName}
---------------------------------------------
|             DescribeInstances             |
+-------------+-----------------------------+
|  ID         |  i-03342cf2c9847b1d1        |
|  Key        |  practice-key               |
|  Launch     |  2026-12-26T06:51:56+00:00  |
|  PublicIPv4 |  54.117.128.189             |
|  State      |  running                    |
|  Type       |  t3.micro                   |
+-------------+-----------------------------+

$ aws ec2 stop-instances --instance-ids i-03342cf2c9847b1d1 --output text
STOPPINGINSTANCES	i-03342cf2c9847b1d1
CURRENTSTATE	64	stopping
PREVIOUSSTATE	16	running

$ aws ec2 wait instance-stopped --instance-ids i-03342cf2c9847b1d1

$ aws ec2 describe-instances --instance-ids i-03342cf2c9847b1d1 --output table --query Reservations[].Instances[].{ID:InstanceId,Type:InstanceType,State:State.Name,Launch:LaunchTime,PublicIPv4:PublicIpAddress,Key:KeyName}
---------------------------------------------
|             DescribeInstances             |
+-------------+-----------------------------+
|  ID         |  i-03342cf2c9847b1d1        |
|  Key        |  practice-key               |
|  Launch     |  2026-12-26T06:51:56+00:00  |
|  PublicIPv4 |  None                       |
|  State      |  stopped                    |
|  Type       |  t3.micro                   |
+-------------+-----------------------------+

$ aws ec2 start-instances --instance-ids i-03342cf2c9847b1d1 --output text
STARTINGINSTANCES	i-03342cf2c9847b1d1
CURRENTSTATE	0	pending
PREVIOUSSTATE	80	stopped

$ aws ec2 wait instance-status-ok --instance-ids i-03342cf2c9847b1d1

$ aws ec2 describe-instances --instance-ids i-03342cf2c9847b1d1 --output table --query Reservations[].Instances[].{ID:InstanceId,Type:InstanceType,State:State.Name,Launch:LaunchTime,PublicIPv4:PublicIpAddress,Key:KeyName}
---------------------------------------------
|             DescribeInstances             |
+-------------+-----------------------------+
|  ID         |  i-03342cf2c9847b1d1        |
|  Key        |  practice-key               |
|  Launch     |  2026-12-26T07:04:21+00:00  |
|  PublicIPv4 |  3.39.191.172               |
|  State      |  running                    |
|  Type       |  t3.micro                   |
+-------------+-----------------------------+
```

| 항목 | 끄기 전 | 다시 켠 뒤 | 결과 |
|---|---|---|---|
| 인스턴스 ID | `i-03342cf2c9847b1d1` | `i-03342cf2c9847b1d1` | 남음 |
| 호스트 이름(사설 IP) | `ip-172-31-46-186` | `ip-172-31-46-186` | 남음 |
| 디스크의 파일 `~/memo.txt` | 있음 | 있음 | 남음 |
| 웹 페이지와 Nginx 설정 | 200 OK | 200 OK | 남음 (`systemctl enable`로 자동 실행) |
| 공인 IPv4 | `54.117.128.189` | `3.39.191.172` | **사라지고 새 주소로 바뀜** |
| 메모리의 파일 `/dev/shm/memo.txt` | 있음 | 없음 | **사라짐** |
| 부팅 시각 | 06:52:01 UTC | 07:04:25 UTC | **새로 시작** |

끄기 전:

```text
# 실행 시각: 2026-12-26 16:03:37 KST

$ hostname
ip-172-31-46-186

$ whoami
ubuntu

인스턴스 ID: i-03342cf2c9847b1d1
공인 IPv4: 54.117.128.189

$ uptime -s
2026-12-26 06:52:01

$ cat /home/ubuntu/memo.txt
디스크에 적은 메모

$ cat /dev/shm/memo.txt
메모리에 적은 메모

$ systemctl is-active nginx
active

$ curl -sS -I http://localhost
HTTP/1.1 200 OK
Server: nginx/1.28.3 (Ubuntu)
Date: Sat, 26 Dec 2026 07:03:37 GMT
Content-Type: text/html
Content-Length: 97
Last-Modified: Sat, 26 Dec 2026 06:57:32 GMT
Connection: keep-alive
ETag: "6b2f655c-61"
Accept-Ranges: bytes
```

다시 켠 뒤:

```text
# 실행 시각: 2026-12-26 16:07:10 KST

$ hostname
ip-172-31-46-186

$ whoami
ubuntu

인스턴스 ID: i-03342cf2c9847b1d1
공인 IPv4: 3.39.191.172

$ uptime -s
2026-12-26 07:04:25

$ cat /home/ubuntu/memo.txt
디스크에 적은 메모

$ cat /dev/shm/memo.txt
cat: /dev/shm/memo.txt: No such file or directory
(종료 코드 1)

$ systemctl is-active nginx
active

$ curl -sS -I http://localhost
HTTP/1.1 200 OK
Server: nginx/1.28.3 (Ubuntu)
Date: Sat, 26 Dec 2026 07:07:11 GMT
Content-Type: text/html
Content-Length: 97
Last-Modified: Sat, 26 Dec 2026 06:57:32 GMT
Connection: keep-alive
ETag: "6b2f655c-61"
Accept-Ranges: bytes
```

**서버를 오래 켜 두게 된다면 먼저 확인할 것**

가장 먼저 **요금**을 확인한다. 켜져 있는 동안 인스턴스와 공인 IPv4 요금이 계속 쌓이고, 꺼도 볼륨 요금은 남기 때문이다. 그다음은 **주소**다. 위 표처럼 껐다 켜면 공인 IP가 바뀌므로, 주소가 고정돼야 하면 탄력적 IP가 필요한지 정한다. 마지막으로 SSH가 여전히 내 IP에만 열려 있는지 본다. 판단 기준은 "디스크에 있는 것은 남고, 메모리와 자동 할당 주소는 사라진다"이다.
