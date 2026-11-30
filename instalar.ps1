# Instalador del CRM de WhatsApp con IA para Windows (version en espanol de Mexico).
# Equivale a instalar.sh del Mac. Pega esto en PowerShell:
#   irm https://raw.githubusercontent.com/SMO801019/crm-whatsapp-ia/main/instalar.ps1 | iex
# O, con la carpeta ya descargada, dentro de ella:
#   powershell -ExecutionPolicy Bypass -File .\instalar.ps1
# Volver a ejecutarlo actualiza el codigo sin tocar tus datos (.env, agente.md, datos\).

function Instalar-CrmWhatsapp {
  $ErrorActionPreference = "Stop"
  $ProgressPreference = "SilentlyContinue"
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

  $Repositorio = "SMO801019/crm-whatsapp-ia"
  $Carpeta = Join-Path $HOME "crm-whatsapp"
  $Zip = "https://github.com/$Repositorio/archive/refs/heads/main.zip"

  function Ok($t) { Write-Host "  OK  $t" -ForegroundColor Green }
  function Falla($t) { throw $t }

  Write-Host "`nInstalando el CRM de WhatsApp con IA en $Carpeta`n" -ForegroundColor Cyan

  # 1. Node.js 22.13 o superior
  if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Start-Process "https://nodejs.org/es/download"
    Falla "Falta Node.js. Se abrio nodejs.org: instala la version LTS, cierra PowerShell, abrelo de nuevo y vuelve a pegar el comando."
  }
  $ver = (& node -v).TrimStart("v").Split(".")
  if ([int]$ver[0] -lt 22 -or ([int]$ver[0] -eq 22 -and [int]$ver[1] -lt 13)) {
    Start-Process "https://nodejs.org/es/download"
    Falla "Tu Node.js es v$($ver -join '.') y hace falta 22.13 o superior. Instala la LTS y vuelve a pegar el comando."
  }
  Ok "Node.js v$($ver -join '.')"

  # 2. El codigo: el de esta carpeta si se ejecuta desde ella; si no, se descarga de GitHub
  $origen = $null
  if ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot "scripts\arrancar.mjs")) -and ($PSScriptRoot -ne $Carpeta)) {
    $origen = $PSScriptRoot
  } elseif (-not $PSScriptRoot -or ($PSScriptRoot -ne $Carpeta)) {
    $tmp = Join-Path $env:TEMP ("crm-" + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
      Invoke-WebRequest -Uri $Zip -OutFile (Join-Path $tmp "crm.zip") -UseBasicParsing
      Expand-Archive -Path (Join-Path $tmp "crm.zip") -DestinationPath $tmp -Force
    } catch { Falla "No se pudo descargar el CRM de github.com/$Repositorio. Revisa tu internet y que el repositorio sea publico." }
    $origen = (Get-ChildItem $tmp -Directory | Where-Object { $_.Name -like "crm-whatsapp-ia*" } | Select-Object -First 1).FullName
    if (-not $origen) { Falla "El archivo descargado no tiene el formato esperado." }
  }
  New-Item -ItemType Directory -Path $Carpeta -Force | Out-Null
  if ($origen) {
    Get-ChildItem -Path $origen -Force | Where-Object { $_.Name -notin @(".git", "node_modules", ".next", "datos", ".env", "agente.md") } |
      Copy-Item -Destination $Carpeta -Recurse -Force
  }
  Ok "Descargado"

  # 3. Piezas y compilacion
  Push-Location $Carpeta
  try {
    New-Item -ItemType Directory -Path "logs" -Force | Out-Null
    $env:npm_config_update_notifier = "false"
    $registro = Join-Path $Carpeta "logs\instalacion.log"
    Write-Host "  ...  Instalando piezas (unos minutos la primera vez)"
    & cmd /c "npx --yes pnpm@11.9.0 install --frozen-lockfile >> `"$registro`" 2>&1"
    if ($LASTEXITCODE -ne 0) { Falla "No se pudieron instalar las piezas. Detalle en $registro" }
    Write-Host "  ...  Preparando la aplicacion"
    & node scripts/instalar.mjs
    if ($LASTEXITCODE -ne 0) { Falla "No se pudo preparar la aplicacion. Detalle en $registro" }
    Ok "Aplicacion preparada"
  } finally { Pop-Location }

  # 4. Lanzador 'Abrir CRM' en la carpeta y en el Escritorio
  $bat = "@echo off`r`ncd /d `"$Carpeta`"`r`ntitle CRM WhatsApp - deja esta ventana abierta (Ctrl+C para parar)`r`nnode scripts\arrancar.mjs`r`npause`r`n"
  Set-Content -Path (Join-Path $Carpeta "Abrir CRM.bat") -Value $bat -Encoding ASCII
  $escritorio = [Environment]::GetFolderPath("Desktop")
  if ($escritorio) { Set-Content -Path (Join-Path $escritorio "Abrir CRM WhatsApp.bat") -Value $bat -Encoding ASCII }
  Ok "Acceso 'Abrir CRM WhatsApp' en tu Escritorio"

  # 5. Abrir
  Write-Host "`nAbriendo tu CRM en el navegador (http://localhost:8000). Deja esta ventana abierta; para pararlo, Ctrl+C`n" -ForegroundColor Cyan
  Push-Location $Carpeta
  try { & node scripts/arrancar.mjs } finally { Pop-Location }
}

try { Instalar-CrmWhatsapp } catch { Write-Host "  ERROR  $($_.Exception.Message)" -ForegroundColor Red }
