<#
.SYNOPSIS
  Cria uma distro Ubuntu 22.04 dedicada no WSL2 e instala o servidor MixMaster nela.

.EXAMPLE
  .\windows\setup-wsl.ps1
  .\windows\setup-wsl.ps1 -Password MinhaSenha123

.NOTES
  Nao toca em outras distros WSL. Para desfazer tudo: wsl --unregister Ubuntu-22.04
#>
param(
    [string]$Distro   = 'Ubuntu-22.04',
    [string]$User     = 'mixmaster',
    [string]$Password = 'admin'   # usuario/senha do MySQL e da conta de jogo (so letras e numeros)
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

if ($Password -notmatch '^[A-Za-z0-9]+$') { throw 'Password deve conter apenas letras e numeros.' }

$existing = (wsl -l -q) -replace "`0", '' | ForEach-Object { $_.Trim() }
if ($existing -contains $Distro) {
    Write-Host "A distro '$Distro' ja existe; reutilizando." -ForegroundColor Yellow
} else {
    Write-Host "Instalando $Distro..." -ForegroundColor Cyan
    wsl --install $Distro --no-launch
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao instalar a distro.' }
}

Write-Host 'Criando usuario e ativando systemd...' -ForegroundColor Cyan
# Barras normais: o wsl.exe consome as invertidas ao repassar argumentos
$repoFwd   = $repo.Replace('\', '/')
$bootstrap = (wsl -d $Distro -u root -- wslpath -a "$repoFwd/windows/wsl-bootstrap.sh").Trim()
wsl -d $Distro -u root -- bash $bootstrap $User
if ($LASTEXITCODE -ne 0) { throw 'Falha no bootstrap da distro.' }
wsl --terminate $Distro   # aplica o /etc/wsl.conf (systemd + usuario padrao)

Write-Host 'Rodando setup.sh (leva varios minutos; baixa ~650 MB de MySQL)...' -ForegroundColor Cyan
$setup = (wsl -d $Distro -- wslpath -a "$repoFwd/setup.sh").Trim()
wsl -d $Distro --cd '~' -- env "MIXMASTER_PASSWORD=$Password" bash $setup
if ($LASTEXITCODE -ne 0) { throw 'setup.sh falhou. Veja a saida acima.' }

Write-Host "`nPronto. Agora gere o launcher: .\windows\make-launcher.ps1 -ClientDir '<pasta do MixMaster.exe>'" -ForegroundColor Green
