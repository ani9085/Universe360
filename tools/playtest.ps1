# 사람에게 해 보게 할 때 켜는 것 (docs/playtest.md). 이 컴퓨터에서 하던 여행은 건드리지 않고, 사람마다 저장할 자리를 따로 둔다.
#   powershell -ExecutionPolicy Bypass -File tools/playtest.ps1 -Person 1     체험판을 빈 여행으로. 같은 번호면 그 사람이 하던 여행으로 이어진다
#   powershell -ExecutionPolicy Bypass -File tools/playtest.ps1 -Letter 5     정식 게임. 지워진 편지(5 또는 12)를 가방에 든 여행. 켤 때마다 처음부터
#   -Quiet 를 붙이면 소리 없이 켠다
# 이 파일은 맨 앞에 UTF-8 표시(BOM)가 있어야 한다. 없으면 윈도우의 PowerShell 이 한글을 잘못 읽어 아래의 확인을 건너뛴다.
param([int]$Person = 0, [ValidateSet(0, 5, 12)][int]$Letter = 0, [switch]$Quiet, [int]$Wait = 45)

$root = Split-Path $PSScriptRoot -Parent
if (($Person -lt 1) -eq ($Letter -eq 0)) { Write-Host "-Person <번호> 와 -Letter <5 또는 12> 가운데 하나만 적어 주세요."; exit 1 }
$game = if ($Letter) { Join-Path $root "build\windows\DearUniverse.exe" } else { Join-Path $root "build\demo\DearUniverseDemo.exe" }
if (-not ((Test-Path $game) -and (Test-Path ($game -replace '\.exe$', '.pck')))) { Write-Host "게임이 아직 없어요. tools/windows/export.sh 와 tools/windows/export.sh demo 로 먼저 만들어 주세요."; exit 1 }

$name = if ($Letter) { "letter$Letter" } else { "person$Person" }
$home_ = Join-Path $root "docs\evidence\_tmp\playtest\$name"
$saves = Join-Path $home_ "Universe360"
New-Item -ItemType Directory -Force $saves | Out-Null
if ($Letter) { Copy-Item (Join-Path $root "docs\playtest\letter$Letter.json") (Join-Path $saves "save_v3.json") -Force }
elseif (Test-Path (Join-Path $saves "save_v3.json")) { Write-Host "$Person 번이 하던 여행이 있어요. 새 사람이면 다른 번호로 켜 주세요." }

# 켰다고 말하기 전에 세 가지를 본다: 프로그램이 떴는가, 창이 열렸는가, 이 사람의 자리에 적고 있는가.
# 백신이 막거나 저장 자리가 다르면 하던 여행에 섞이므로, 하나라도 아니면 시작하지 않는다.
# -File 로 켠 창은 이 일만 하러 떴으니 통째로 닫아도 된다. 쓰고 있던 창에서 바로 불렀으면 그 창은 닫지 않는다.
$alone = @([Environment]::GetCommandLineArgs() -match '^[-/]f').Count -gt 0
function Stop-Here([string]$why, $game_ = $null) {
    if ($game_ -and -not $game_.HasExited) { Stop-Process -Id $game_.Id -Force -Confirm:$false }
    Write-Host "켜지 못했어요. $why"
    Write-Host "이대로 시험을 시작하지 마세요."
    if ($alone) { Stop-Process -Id $PID -Force -Confirm:$false }      # 붙잡힌 일이 남아 있으면 exit 로는 끝나지 않는다
    exit 1
}
$log = Join-Path $saves "logs\godot.log"
$from = Get-Date
Write-Host "켜는 중이에요. 길면 $wait 초까지 걸려요."
# 백신이 붙잡으면 시작하라는 명령부터 돌아오지 않는다. 그래서 따로 시키고, 시간이 지나면 그만둔다
# 저장할 자리는 그 안에서만 바꾼다. 여기서 바꾸면 쓰던 창에 남아, 그 창에서 다음에 켜는 진짜 게임까지 시험하는 자리에 저장한다
$task = Start-Job -ArgumentList $game, ([bool]$Quiet), $home_ -ScriptBlock {
    param($game, $quiet, $home_)
    $env:APPDATA = $home_
    $with = @{ FilePath = $game; WorkingDirectory = Split-Path $game; PassThru = $true; ErrorAction = "Stop" }
    if ($quiet) { $with.ArgumentList = "--audio-driver", "Dummy" }
    (Start-Process @with).Id
}
if (-not (Wait-Job $task -Timeout $wait)) { Stop-Here "$wait 초가 지나도 프로그램이 시작되지 않았어요. 백신이 막고 있는지 봐 주세요. 뒤늦게 창이 열리면 닫고 다시 켜 주세요: $game" }
$id = Receive-Job $task -ErrorVariable broken -ErrorAction SilentlyContinue
if ($broken -or -not $id) { Stop-Here "프로그램을 시작할 수 없었어요: $broken" }
$running = Get-Process -Id $id -ErrorAction SilentlyContinue
if (-not $running) { Stop-Here "게임이 바로 꺼졌어요." }
while ($true) {
    $running.Refresh()
    if ($running.HasExited) { Stop-Here "게임이 바로 꺼졌어요." }
    if ($running.MainWindowHandle -ne 0) { break }
    if (((Get-Date) - $from).TotalSeconds -gt $wait) { Stop-Here "$wait 초를 기다려도 창이 열리지 않았어요. 백신이 막고 있는지 봐 주세요." $running }
    Start-Sleep -Milliseconds 300
}
while (-not ((Test-Path $log) -and (Get-Item $log).LastWriteTime -ge $from)) {
    $running.Refresh()
    if ($running.HasExited) { Stop-Here "창은 열렸지만 곧 꺼졌어요." }
    if (((Get-Date) - $from).TotalSeconds -gt $wait) { Stop-Here "게임이 이 자리에 적지 않아요: $saves" $running }
    Start-Sleep -Milliseconds 300
}
Write-Host "켰어요. 창이 열린 것과 저장하는 자리를 확인했어요: $saves"
