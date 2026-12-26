# 내 PC(Windows)에서 실행한다.
# 사용법: powershell -ExecutionPolicy Bypass -File pc.ps1 <key|web|outside|ai|before|after|cleanup> <공인 IPv4>
param([string]$Step = '', [string]$Ip = '')

$here = $PSScriptRoot
$logs = Join-Path $here 'logs'
$ssh = Join-Path $HOME '.ssh'
$key = Join-Path $ssh 'practice-key.pem'
$download = Join-Path (Join-Path $HOME 'Downloads') 'practice-key.pem'
$login = "ubuntu@$Ip"
$options = @('-i', $key, '-o', 'StrictHostKeyChecking=accept-new', '-o', 'ConnectTimeout=15')
New-Item -ItemType Directory -Force $logs, $ssh | Out-Null

function Save($name) { process { $_; "$_" | Out-File (Join-Path $logs "pc-$name.txt") -Append -Encoding utf8 } }

function Protect-Key {
    if (Test-Path $download) { Move-Item $download $key -Force }
    if (-not (Test-Path $key)) { Write-Host "[중단] 다운로드 폴더에 practice-key.pem이 없습니다."; exit 1 }
    $who = whoami
    & {
        "# 실행 시각: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
        '> icacls practice-key.pem   (권한을 바꾸기 전)'
        icacls $key
        '> icacls practice-key.pem /inheritance:r /grant:r "나:R"'
        icacls $key /inheritance:r /grant:r "${who}:R"
        '> icacls practice-key.pem   (바꾼 뒤: 나만 읽기)'
        icacls $key
    } | Save 'key'
}

function Invoke-Server($name) {
    if ($Ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { Write-Host '[중단] 명령 끝에 인스턴스의 공인 IPv4 주소를 적어 주세요.'; exit 1 }
    if (-not (Test-Path $key)) { Write-Host '[중단] 먼저 key 단계를 실행하세요.'; exit 1 }
    scp @options (Join-Path $here 'server.sh') (Join-Path $here 'call_once.py') "${login}:"
    if ($LASTEXITCODE -ne 0) { Write-Host '[중단] 서버에 접속하지 못했습니다. 위 영어 메시지를 그대로 보내 주세요.'; exit 1 }
    Write-Host "> ssh -i practice-key.pem $login"
    ssh -t @options $login "bash server.sh $name"
    $code = $LASTEXITCODE
    scp @options "${login}:log-$name.txt" (Join-Path $logs "server-$name.txt")
    if ($code -ne 0) { Write-Host "[확인 필요] 서버 작업이 종료 코드 $code 로 끝났습니다."; exit 1 }
    Write-Host "[완료] logs\server-$name.txt 에 저장했습니다."
}

switch ($Step) {
    'key' { Protect-Key }
    { $_ -in 'web', 'ai', 'before', 'after' } { Invoke-Server $Step }
    'outside' {
        & {
            "# 실행 시각: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
            "> curl.exe -sS -I --max-time 10 http://$Ip   (보안 그룹이 80번을 막으므로 실패하는 것이 정상)"
            curl.exe -sS -I --max-time 10 "http://$Ip" 2>&1
            "(종료 코드 $LASTEXITCODE)"
        } | Save 'outside'
    }
    'cleanup' {
        & {
            "# 실행 시각: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
            if (Test-Path $key) {
                # key 단계에서 읽기 권한만 남겼으므로, 지우기 전에 내 계정에 모든 권한을 준다.
                '> icacls practice-key.pem /grant:r "나:F"'
                icacls $key /grant:r "$(whoami):F" 2>&1
                '> Remove-Item practice-key.pem'
                Remove-Item $key -Force 2>&1
            }
            '> Test-Path practice-key.pem'
            Test-Path $key
        } | Save 'cleanup'
    }
    default { Write-Host '사용법: pc.ps1 <key|web|outside|ai|before|after|cleanup> <공인 IPv4>' }
}
