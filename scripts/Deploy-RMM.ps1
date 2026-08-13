#requires -version 5.1
# Sanitized public version. Adjust paths/hash before use.
$ErrorActionPreference = "Stop"
$ComputerName = $env:COMPUTERNAME
$InstallerName = "AGENT_469339_V10_15_4_RW.EXE"
$NetworkInstaller = "[COLOQUE O DESTINO DO SEU INSTALADOR AQUI]"
$DeployRoot = "C:\ProgramData\RMM-Deploy"
$LocalInstaller = Join-Path $DeployRoot $InstallerName
$LocalLog = Join-Path $DeployRoot "deploy.log"
$InstallerLog = Join-Path $DeployRoot "inno-setup.log"
$SuccessFlag = Join-Path $DeployRoot "SUCCESS.json"
$StartedFlag = Join-Path $DeployRoot "STARTED.flag"
$CentralLogDir = "[COLOQUE O DESTINO DO SEU LOG AQUI]"
$ExpectedHash = "COLOQUE_AQUI_O_SHA256_DO_INSTALADOR"
$ServiceName = "Advanced Monitoring Agent"
$AgentPath = "C:\Program Files (x86)\Advanced Monitoring Agent\winagent.exe"
function Write-Log { param([string]$Message); $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"; "$Timestamp [$ComputerName] $Message" | Out-File -FilePath $LocalLog -Append -Encoding UTF8 }
New-Item -Path $DeployRoot -ItemType Directory -Force | Out-Null
Write-Log "===== INÍCIO DO DEPLOY RMM ====="
if (Test-Path $SuccessFlag) { Write-Log "SUCCESS.json encontrado. Instalador não será executado."; exit 0 }
$Service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
$AgentExists = Test-Path $AgentPath
if ($Service -or $AgentExists) {
    Write-Log "Agente já instalado. Instalador não será executado."
    $Result = [ordered]@{ ComputerName=$ComputerName; Status="ALREADY_INSTALLED"; Service=if($Service){$Service.Status.ToString()}else{$null}; AgentPath=$AgentPath; Timestamp=(Get-Date).ToString("o") }
    $Result | ConvertTo-Json | Set-Content -Path $SuccessFlag -Encoding UTF8
    exit 0
}
if (-not (Test-Path $NetworkInstaller)) { Write-Log "ERRO: instalador não encontrado: $NetworkInstaller"; exit 10 }
Copy-Item -Path $NetworkInstaller -Destination $LocalInstaller -Force
$ActualHash = (Get-FileHash -Path $LocalInstaller -Algorithm SHA256).Hash
Write-Log "SHA256 encontrado: $ActualHash"
if ($ExpectedHash -eq "COLOQUE_AQUI_O_SHA256_DO_INSTALADOR" -or $ActualHash -ne $ExpectedHash) { Write-Log "ERRO CRÍTICO: SHA-256 inválido ou não configurado."; exit 11 }
New-Item -Path $StartedFlag -ItemType File -Force | Out-Null
$Arguments = @("/VERYSILENT","/SUPPRESSMSGBOXES","/NORESTART","/SP-","/LOG=`"$InstallerLog`"")
$Process = Start-Process -FilePath $LocalInstaller -ArgumentList $Arguments -Wait -PassThru
$ExitCode = $Process.ExitCode
Write-Log "ExitCode=$ExitCode"
if ($ExitCode -ne 0) { Write-Log "FALHA: instalador retornou código diferente de zero."; exit $ExitCode }
$Service = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
$AgentExists = Test-Path $AgentPath
if (-not $Service -or -not $AgentExists) { Write-Log "ERRO: ExitCode=0, mas o agente não foi encontrado."; exit 20 }
$Version = (Get-Item $AgentPath).VersionInfo.ProductVersion
$Result = [ordered]@{ ComputerName=$ComputerName; Status="SUCCESS"; ExitCode=$ExitCode; AgentVersion=$Version; Service=$Service.Status.ToString(); InstallerHash=$ActualHash; Timestamp=(Get-Date).ToString("o") }
$Result | ConvertTo-Json | Set-Content -Path $SuccessFlag -Encoding UTF8
try { New-Item -Path $CentralLogDir -ItemType Directory -Force | Out-Null; Copy-Item -Path $LocalLog -Destination "$CentralLogDir\deploy.log" -Force; if(Test-Path $InstallerLog){Copy-Item -Path $InstallerLog -Destination "$CentralLogDir\inno-setup.log" -Force}; Copy-Item -Path $SuccessFlag -Destination "$CentralLogDir\SUCCESS.json" -Force; Copy-Item -Path $StartedFlag -Destination "$CentralLogDir\STARTED.flag" -Force } catch { Write-Log "AVISO: não foi possível copiar os logs para o servidor." }
Write-Log "===== DEPLOY RMM FINALIZADO ====="
exit 0
