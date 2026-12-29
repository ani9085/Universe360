# 사람에게 해 보게 할 때 켜는 것 (docs/playtest.md). 이 컴퓨터에서 하던 여행은 건드리지 않고, 사람마다 저장할 자리를 따로 둔다.
#   powershell -ExecutionPolicy Bypass -File tools/playtest.ps1 -Person 1     체험판을 빈 여행으로. 같은 번호면 그 사람이 하던 여행으로 이어진다
#   powershell -ExecutionPolicy Bypass -File tools/playtest.ps1 -Letter 5     정식 게임. 지워진 편지(5 또는 12)를 가방에 든 여행. 켤 때마다 처음부터
#   -Quiet 를 붙이면 소리 없이 켠다
# 이 파일은 맨 앞에 UTF-8 표시(BOM)가 있어야 한다. 없으면 윈도우의 PowerShell 이 한글을 잘못 읽어 아래의 확인을 건너뛴다.
param([int]$Person = 0, [ValidateSet(0, 5, 12)][int]$Letter = 0, [switch]$Quiet)

$root = Split-Path $PSScriptRoot -Parent
if (($Person -lt 1) -eq ($Letter -eq 0)) { Write-Host "-Person <번호> 와 -Letter <5 또는 12> 가운데 하나만 적어 주세요."; exit 1 }
$game = if ($Letter) { Join-Path $root "build\windows\DearUniverse.exe" } else { Join-Path $root "build\demo\DearUniverseDemo.exe" }
if (-not (Test-Path $game)) { Write-Host "게임이 아직 없어요. tools/windows/export.sh 와 tools/windows/export.sh demo 로 먼저 만들어 주세요."; exit 1 }

$name = if ($Letter) { "letter$Letter" } else { "person$Person" }
$home_ = Join-Path $root "docs\evidence\_tmp\playtest\$name"
$saves = Join-Path $home_ "Universe360"
New-Item -ItemType Directory -Force $saves | Out-Null
if ($Letter) { Copy-Item (Join-Path $root "docs\playtest\letter$Letter.json") (Join-Path $saves "save_v3.json") -Force }
elseif (Test-Path (Join-Path $saves "save_v3.json")) { Write-Host "$Person 번이 하던 여행이 있어요. 새 사람이면 다른 번호로 켜 주세요." }

$env:APPDATA = $home_
$with = @{ FilePath = $game; WorkingDirectory = Split-Path $game }
if ($Quiet) { $with.ArgumentList = "--audio-driver", "Dummy" }
Start-Process @with
Write-Host "켰어요. 저장하는 자리: $saves"
