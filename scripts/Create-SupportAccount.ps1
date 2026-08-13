#requires -version 5.1
# Sanitized public version. Password is intentionally externalized.
$ErrorActionPreference = "Stop"
$ComputerName = $env:COMPUTERNAME
$Username = "support"
$DisplayName = "Suporte Técnico"
$Description = "Conta local para suporte técnico"
$LocalRoot = "C:\ProgramData\LocalSupportAccount"
$LocalLog = Join-Path $LocalRoot "support-account.log"
$CentralRoot = "[COLOQUE O DESTINO DO SEU LOG AQUI]"
$ComputerLogDir = Join-Path $CentralRoot $ComputerName
$SecretFile = Join-Path $PSScriptRoot "support-secret.ps1"
function Write-Log { param([string]$Message); $Timestamp=Get-Date -Format "yyyy-MM-dd HH:mm:ss"; "$Timestamp [$ComputerName] $Message" | Out-File -FilePath $LocalLog -Append -Encoding UTF8 }
New-Item -Path $LocalRoot -ItemType Directory -Force | Out-Null
if (-not (Test-Path $SecretFile)) { Write-Log "ERRO: arquivo privado de senha não encontrado."; exit 90 }
. $SecretFile
if ([string]::IsNullOrWhiteSpace($SupportPassword)) { Write-Log "ERRO: `$SupportPassword não foi definido."; exit 91 }
Write-Log "===== INÍCIO GPO LOCAL SUPPORT ACCOUNT ====="
$SecurePassword = ConvertTo-SecureString $SupportPassword -AsPlainText -Force
$ExistingUser = Get-LocalUser -Name $Username -ErrorAction SilentlyContinue
if (-not $ExistingUser) { New-LocalUser -Name $Username -Password $SecurePassword -FullName $DisplayName -Description $Description -PasswordNeverExpires -UserMayNotChangePassword | Out-Null; Write-Log "Conta '$Username' criada."; $Status="CREATED" } else { Set-LocalUser -Name $Username -Password $SecurePassword; Enable-LocalUser -Name $Username; Write-Log "Conta '$Username' já existia; senha/estado atualizados."; $Status="ALREADY_EXISTS" }
$AdministratorsSID="S-1-5-32-544"
$Members=Get-LocalGroupMember -SID $AdministratorsSID
$IsAdministrator=$Members | Where-Object { $_.Name -match "\\$([regex]::Escape($Username))$" }
if(-not $IsAdministrator){ Add-LocalGroupMember -SID $AdministratorsSID -Member $Username; Write-Log "Conta adicionada aos Administradores locais." } else { Write-Log "Conta já pertence aos Administradores locais." }
$Validation=Get-LocalUser -Name $Username -ErrorAction SilentlyContinue
if(-not $Validation){Write-Log "ERRO: conta não foi encontrada após a configuração."; exit 30}
$Members=Get-LocalGroupMember -SID $AdministratorsSID
$IsAdministrator=$Members | Where-Object { $_.Name -match "\\$([regex]::Escape($Username))$" }
if(-not $IsAdministrator){Write-Log "ERRO: conta não está nos Administradores locais."; exit 31}
$SuccessFlag=Join-Path $LocalRoot "SUCCESS.flag"
Set-Content -Path $SuccessFlag -Value "STATUS=SUCCESS`r`nCOMPUTERNAME=$ComputerName`r`nRESULT=$Status"
try { New-Item -Path $ComputerLogDir -ItemType Directory -Force | Out-Null; Copy-Item -Path $LocalLog -Destination "$ComputerLogDir\support-account.log" -Force; Copy-Item -Path $SuccessFlag -Destination "$ComputerLogDir\SUCCESS.flag" -Force } catch { Write-Log "AVISO: falha ao copiar log para o servidor." }
$SupportPassword=$null; $SecurePassword=$null
Write-Log "===== EXECUÇÃO CONCLUÍDA ====="
exit 0
