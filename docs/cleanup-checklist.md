# 클라우드 자원 점검 및 정리 체크리스트

- 리전: 서울 `ap-northeast-2`, 작업 사용자: `practice-user`
- 시각은 UTC이고 괄호 안은 한국 시각이다.
- 자원 식별자는 [실행 기록](run-log.md)과 같다. 공인 IPv4만 보너스 과제에서 바뀐 뒤의 값을 적었다.

## 1. 자원 점검표

| 자원 | 식별자 | 생성 시각 | 과금 시작 시점 | 정리 후 조회 결과 |
|---|---|---|---|---|
| EC2 인스턴스 | `i-03342cf2c9847b1d1` | 2026-12-26 06:51:56 (15:51:56) | `running` 상태가 된 때부터 초 단위(시작할 때마다 최소 1분) | `terminated` |
| 키페어 | `key-0ea16caa01d25801e` (`practice-key`) | 2026-12-26 06:49:09 (15:49:09) | 요금 없음 | 0개 |
| EBS 볼륨 | `vol-02c1a3e0a8e263d0f` (gp3 8GiB) | 2026-12-26 06:51:57 (15:51:57) | 볼륨을 만든 때부터 삭제할 때까지. 서버를 꺼도 계속 | 0개 |
| 보안 그룹 | `sg-09a02dd8367179041` (`launch-wizard-1`) | 해당 없음 | 요금 없음 | 목록에 없음 (기본 그룹 `default`만 남음) |
| 공인 IPv4 주소 | `3.39.191.172` | 해당 없음 | 주소가 할당된 때부터 초 단위(최소 1분). 자동 할당 주소는 서버를 끄면 반납 | 인스턴스 종료로 반납, `PublicIPv4`가 `None` |

## 2. 자원이 어떤 조작으로 생겼나

| 구분 | 자원 | 생긴 이유 |
|---|---|---|
| 직접 만듦 | EC2 인스턴스 | 인스턴스 시작 화면에서 **인스턴스 시작**을 누름 |
| 직접 만듦 | 키페어 | 같은 화면에서 **새 키 페어 생성**을 누름 |
| 함께 생김 | EBS 볼륨 | 운영체제를 담을 루트 디스크로 인스턴스와 함께 생성됨 |
| 함께 생김 | 보안 그룹 | SSH를 "내 IP"로 허용하자 시작 화면이 `launch-wizard-1`을 만듦 |
| 함께 생김 | 공인 IPv4 | 기본 서브넷 설정에 따라 자동으로 할당됨 |

함께 생긴 자원은 따로 만든 적이 없어서 빠뜨리기 쉽다. 특히 보안 그룹과 키페어는 인스턴스를 종료해도 자동으로 지워지지 않아 따로 삭제했다.

## 3. 빠뜨린 자원이 없는지 확인한 방법

1. **인스턴스 ID를 기준으로 추적했다.** 인스턴스에 연결된 볼륨, 보안 그룹, 키페어, 공인 IP를 차례로 조회해 [실행 기록 2-2](run-log.md)의 목록을 만들었다.
2. **삭제한 뒤에는 ID로 찾지 않고 서울 리전 전체를 조회했다.** ID로만 조회하면 목록에 처음부터 빠진 자원을 발견할 수 없기 때문이다.
3. 볼륨, 키페어, 탄력적 IP가 모두 0개이고, 보안 그룹은 계정에 처음부터 있던 `default`만 남은 것을 확인했다.

조회하지 않은 범위도 있다. 서울 이외의 리전은 다시 조회하지 않았다(모든 자원을 서울에서만 만들었다). 인스턴스에 딸린 네트워크 인터페이스도 따로 조회하지 않았다.

## 4. 삭제와 재조회 결과

```text
# 실행 시각: 2026-12-26 16:08:28 KST / 리전: ap-northeast-2
삭제할 자원: 인스턴스 i-03342cf2c9847b1d1, 볼륨 vol-02c1a3e0a8e263d0f, 키페어 practice-key, 보안 그룹 sg-09a02dd8367179041
>>> 되돌릴 수 없습니다. 삭제하려면 yes 를 입력하고 Enter를 누르세요.

$ aws ec2 terminate-instances --instance-ids i-03342cf2c9847b1d1 --output text
TERMINATINGINSTANCES	i-03342cf2c9847b1d1
CURRENTSTATE	32	shutting-down
PREVIOUSSTATE	16	running

$ aws ec2 wait instance-terminated --instance-ids i-03342cf2c9847b1d1

$ aws ec2 delete-key-pair --key-name practice-key --output text
key-0ea16caa01d25801e	True

$ aws ec2 delete-security-group --group-id sg-09a02dd8367179041 --output text
sg-09a02dd8367179041	True

## 다시 조회 (서울 리전 전체)

$ aws ec2 describe-instances --output table --query Reservations[].Instances[].{ID:InstanceId,State:State.Name,PublicIPv4:PublicIpAddress}
-----------------------------------------------------
|                 DescribeInstances                 |
+---------------------+--------------+--------------+
|         ID          | PublicIPv4   |    State     |
+---------------------+--------------+--------------+
|  i-03342cf2c9847b1d1|  None        |  terminated  |
+---------------------+--------------+--------------+

$ aws ec2 describe-volumes --query length(Volumes)
0

$ aws ec2 describe-key-pairs --query length(KeyPairs)
0

$ aws ec2 describe-security-groups --output table --query SecurityGroups[].{ID:GroupId,Name:GroupName}
-------------------------------------
|      DescribeSecurityGroups       |
+-----------------------+-----------+
|          ID           |   Name    |
+-----------------------+-----------+
|  sg-049f9eacc6138e56a |  default  |
+-----------------------+-----------+

$ aws ec2 describe-addresses --query length(Addresses)
0
```

종료한 인스턴스는 한동안 `terminated` 상태로 목록에 남는다. 이 상태에서는 인스턴스 요금이 나오지 않는다.

내 PC에 있던 프라이빗 키 파일도 삭제했다. 처음에는 지워지지 않아(`True`) 권한을 고친 뒤 다시 지웠다([오류 기록](troubleshooting.md)). 마지막 `False`는 파일이 더 이상 없다는 뜻이다.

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

남겨 둔 것: IAM 사용자 `practice-user`(요금 없음).

## 5. CloudTrail 이벤트 2건

| 이벤트 | 시각 | 사용자 | 인스턴스 ID |
|---|---|---|---|
| `RunInstances` | 2026-12-26 06:51:56 (15:51:56) | `practice-user` | `i-03342cf2c9847b1d1` |
| `TerminateInstances` | 2026-12-26 07:09:06 (16:09:06) | `practice-user` | `i-03342cf2c9847b1d1` |

```text
# 실행 시각: 2026-12-26 16:25:21 KST / 리전: ap-northeast-2

$ aws cloudtrail lookup-events --lookup-attributes AttributeKey=ResourceName,AttributeValue=i-03342cf2c9847b1d1 --output table --query Events[?EventName=='RunInstances' || EventName=='TerminateInstances'].{Time:EventTime,Event:EventName,User:Username,Instance:'i-03342cf2c9847b1d1'}
---------------------------------------------------------------------------------------------
|                                       LookupEvents                                        |
+--------------------+-----------------------+-----------------------------+----------------+
|        Event       |       Instance        |            Time             |     User       |
+--------------------+-----------------------+-----------------------------+----------------+
|  TerminateInstances|  i-03342cf2c9847b1d1  |  2026-12-26T07:09:06+00:00  |  practice-user |
|  RunInstances      |  i-03342cf2c9847b1d1  |  2026-12-26T06:51:56+00:00  |  practice-user |
+--------------------+-----------------------+-----------------------------+----------------+
```

## 6. 비용

| 자원 | 요금 기준 | 서버를 끄기만 하면 | 삭제하면 |
|---|---|---|---|
| EC2 인스턴스 | 켜져 있는 시간 | 멈춤 | 멈춤 |
| EBS 볼륨 | 만들어 둔 용량과 기간 | **계속 나감** | 멈춤 |
| 공인 IPv4(자동 할당) | 주소를 가진 시간, 시간당 $0.005 | 주소가 반납돼 멈춤 | 멈춤 |
| 키페어, 보안 그룹 | 없음 | 없음 | 없음 |

시점이 다른 이유는 빌리는 대상이 다르기 때문이다. 인스턴스는 CPU와 메모리를 쓰는 시간에, 볼륨은 저장 공간을 차지하는 기간에, 공인 IPv4는 주소를 차지하는 시간에 요금이 붙는다. 근거: [EC2 상태별 과금](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-instance-lifecycle.html), [EBS 요금](https://aws.amazon.com/ebs/pricing/), [공인 IPv4 요금](https://aws.amazon.com/vpc/pricing/)

**이번 실습의 예상 비용:** 생성부터 종료까지 약 17분이다. `t3.micro`를 시간당 약 $0.013, 공인 IPv4를 $0.005로 계산하면 합쳐서 약 $0.005이고, 여기에 8GiB 볼륨 17분치가 조금 더해진다. 무료 플랜이라 카드로 청구되지 않고 크레딧에서 빠진다. 실제 차감액은 확인하지 않은 추정값이다.

**끄기만 하고 지우지 않으면 무엇에 요금이 나갈까**

**EBS 볼륨** 요금이 계속 나간다. 서버를 꺼도 디스크는 그대로 보관되기 때문이고, 껐다 켠 뒤에도 `~/memo.txt`가 남아 있던 것이 그 증거다. 인스턴스 사용료는 멈추고, 자동으로 받은 공인 IPv4는 끌 때 반납돼(`PublicIPv4`가 `None`) 요금이 멈춘다. 따라서 비용을 완전히 없애려면 끄는 것이 아니라 종료하고 볼륨까지 없어졌는지 조회해야 한다.
