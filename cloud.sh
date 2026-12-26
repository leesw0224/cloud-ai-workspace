#!/usr/bin/env bash
# AWS CloudShell에서 IAM 사용자로 실행한다. 사용법: bash cloud.sh check|list|restart|clean|trail
# 이름이 practice-server인 인스턴스와 거기에 딸린 자원만 다룬다. AWS가 출력하는 시각은 UTC이다.
set -u
export AWS_DEFAULT_REGION=ap-northeast-2 AWS_REGION=ap-northeast-2 AWS_PAGER=""
NAME=practice-server KEY=practice-key IDS="$HOME/practice-ids.txt"

run() { printf '\n$ %s\n' "$*"; "$@"; local code=$?; [ $code -eq 0 ] || echo "(종료 코드 $code)"; return $code; }
header() { echo "# 실행 시각: $(TZ=Asia/Seoul date '+%Y-%m-%d %H:%M:%S KST') / 리전: $AWS_REGION"; }

find_ids() {
  local found
  found=$(aws ec2 describe-instances --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
    --query 'Reservations[].Instances[].InstanceId' --output text) || return 1
  set -- $found
  [ $# -eq 1 ] || { echo "[중단] 이름이 $NAME 인 인스턴스가 1개여야 하는데 $#개입니다: $found"; return 1; }
  IID=$1
  VOL=$(aws ec2 describe-volumes --filters "Name=attachment.instance-id,Values=$IID" --query 'Volumes[].VolumeId' --output text) || return 1
  SG=$(aws ec2 describe-instances --instance-ids "$IID" --query 'Reservations[].Instances[].SecurityGroups[].GroupId' --output text) || return 1
  printf 'IID="%s"\nVOL="%s"\nSG="%s"\n' "$IID" "$VOL" "$SG" > "$IDS"
}
load_ids() { [ -f "$IDS" ] || { echo "[중단] 먼저 bash cloud.sh list 를 실행하세요."; return 1; }; . "$IDS"; }

show_instance() { run aws ec2 describe-instances --instance-ids "$IID" --output table \
  --query 'Reservations[].Instances[].{ID:InstanceId,Type:InstanceType,State:State.Name,Launch:LaunchTime,PublicIPv4:PublicIpAddress,Key:KeyName}'; }

check() { header; run aws sts get-caller-identity; }

list() {
  header; find_ids || return 1
  show_instance
  run aws ec2 describe-instance-credit-specifications --instance-ids "$IID" --output table
  run aws ec2 describe-volumes --volume-ids $VOL --output table --query 'Volumes[].{ID:VolumeId,GiB:Size,Type:VolumeType,Created:CreateTime,State:State}'
  run aws ec2 describe-key-pairs --key-names "$KEY" --output table --query 'KeyPairs[].{ID:KeyPairId,Name:KeyName,Created:CreateTime}'
  run aws ec2 describe-security-groups --group-ids $SG --output json --query 'SecurityGroups[].{ID:GroupId,Name:GroupName,Inbound:IpPermissions[].{Protocol:IpProtocol,From:FromPort,To:ToPort,Source:IpRanges[].CidrIp,SourceV6:Ipv6Ranges[].CidrIpv6}}'
}

restart() {
  header; find_ids || return 1
  show_instance
  run aws ec2 stop-instances --instance-ids "$IID" --output text || return 1
  run aws ec2 wait instance-stopped --instance-ids "$IID" || return 1
  show_instance
  run aws ec2 start-instances --instance-ids "$IID" --output text || return 1
  run aws ec2 wait instance-status-ok --instance-ids "$IID" || return 1
  show_instance
}

clean() {
  header; find_ids || return 1
  echo "삭제할 자원: 인스턴스 $IID, 볼륨 $VOL, 키페어 $KEY, 보안 그룹 $SG"
  echo ">>> 되돌릴 수 없습니다. 삭제하려면 yes 를 입력하고 Enter를 누르세요."
  local answer; IFS= read -r answer </dev/tty; [ "$answer" = yes ] || { echo "취소했습니다. 아무것도 삭제하지 않았습니다."; return 1; }
  run aws ec2 terminate-instances --instance-ids "$IID" --output text || return 1
  run aws ec2 wait instance-terminated --instance-ids "$IID" || return 1
  run aws ec2 delete-key-pair --key-name "$KEY" --output text
  local g v
  for g in $SG; do
    [ "$(aws ec2 describe-security-groups --group-ids "$g" --query 'SecurityGroups[0].GroupName' --output text)" = default ] && continue
    run aws ec2 delete-security-group --group-id "$g" --output text
  done
  for v in $VOL; do aws ec2 wait volume-deleted --volume-ids "$v" 2>/dev/null; done
  echo; echo "## 다시 조회 (서울 리전 전체)"
  run aws ec2 describe-instances --output table --query 'Reservations[].Instances[].{ID:InstanceId,State:State.Name,PublicIPv4:PublicIpAddress}'
  run aws ec2 describe-volumes --query 'length(Volumes)'
  run aws ec2 describe-key-pairs --query 'length(KeyPairs)'
  run aws ec2 describe-security-groups --output table --query 'SecurityGroups[].{ID:GroupId,Name:GroupName}'
  run aws ec2 describe-addresses --query 'length(Addresses)'
}

trail() {
  header; load_ids || return 1
  run aws cloudtrail lookup-events --lookup-attributes "AttributeKey=ResourceName,AttributeValue=$IID" --output table \
    --query "Events[?EventName=='RunInstances' || EventName=='TerminateInstances'].{Time:EventTime,Event:EventName,User:Username,Instance:'$IID'}"
}

case "${1:-}" in
  check|list|restart|clean|trail) "$1" 2>&1 | tee "$HOME/log-$1.txt"; exit "${PIPESTATUS[0]}" ;;
  *) echo "사용법: bash cloud.sh check|list|restart|clean|trail"; exit 2 ;;
esac
