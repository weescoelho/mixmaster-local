<#
.SYNOPSIS
  Gera o MixMaster-Local.bat na pasta do cliente, apontando para o servidor no WSL.

.EXAMPLE
  .\windows\make-launcher.ps1 -ClientDir 'C:\Jogos\MixMaster Titan'
  .\windows\make-launcher.ps1 -ClientDir 'C:\Jogos\MixMaster Titan' -Ip 192.168.0.10 -Password MinhaSenha123

.NOTES
  O IP do WSL2 pode mudar a cada reinicio. Rode este script de novo (e o start.sh no
  servidor) quando isso acontecer.
#>
param(
    [Parameter(Mandatory)][string]$ClientDir,
    [string]$Distro   = 'Ubuntu-22.04',
    [string]$Ip,
    [string]$User     = 'admin',
    [string]$Password = 'admin',
    [string]$Version,
    [int]$Port        = 22005
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $ClientDir)) { throw "Pasta nao encontrada: $ClientDir" }

if (-not $Ip) {
    $Ip = (wsl -d $Distro -- bash -c "ip -4 route get 1.1.1.1 | sed -nE 's/.* src ([0-9.]+).*/\1/p' | head -1").Trim()
}
if (-not $Ip) { throw 'Nao consegui descobrir o IP; informe com -Ip.' }

if (-not $Version) {
    $Version = (wsl -d $Distro --cd '~' -- bash -c "sed -nE 's/^MYVERSION=([^[:space:]]+).*/\1/p' server/lgs/lgs.cfg | head -1").Trim()
    if (-not $Version) { $Version = '3.40000' }
}

$line = "start MixMaster.exe $Version $Ip $Port 0 $User $Password 1 AURORA_BR exit"
$bat  = Join-Path $ClientDir 'MixMaster-Local.bat'
[System.IO.File]::WriteAllText($bat, $line + "`r`n", [System.Text.Encoding]::ASCII)

Write-Host "Criado: $bat" -ForegroundColor Green
Write-Host "  $line"
if (-not (Test-Path -LiteralPath (Join-Path $ClientDir 'MixMaster.exe'))) {
    Write-Host "`n[aviso] MixMaster.exe nao esta em $ClientDir. O .bat precisa ficar na mesma pasta do executavel." -ForegroundColor Yellow
}
