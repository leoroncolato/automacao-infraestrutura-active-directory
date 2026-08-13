#requires -version 5.1
# Sanitized public version. No Assignment ID or Personal Password handling.
$ErrorActionPreference = "Stop"
$ComputerName=$env:COMPUTERNAME
$BasePath= "[COLOQUE O DESTINO DO SEU DIRETORIO PRINCIPAL AQUI]"
$MsiPath=Join-Path $BasePath "TeamViewer\TeamViewer_Full.msi"
$CentralLogRoot=Join-Path $BasePath "Logs"
$CentralComputerPath=Join-Path $CentralLogRoot $ComputerName
$CentralLog=Join-Path $CentralComputerPath "teamviewer.log"
$SuccessFlag=Join-Path $CentralComputerPath "SUCCESS.flag"
$ErrorFlag=Join-Path $CentralComputerPath "FAILED.flag"
$LocalPath="C:\ProgramData\TeamViewer-GPO"
$LocalLog=Join-Path $LocalPath "teamviewer.log"
$LocalMsiLog=Join-Path $LocalPath "teamviewer-msi.log"
function Write-Log { param([string]$Message); $Timestamp=Get-Date -Format "yyyy-MM-dd HH:mm:ss"; $Line="$Timestamp | $ComputerName | $Message"; try{Add-Content -Path $LocalLog -Value $Line -Encoding UTF8}catch{}; try{New-Item -ItemType Directory -Path $CentralComputerPath -Force|Out-Null; Add-Content -Path $CentralLog -Value $Line -Encoding UTF8}catch{}; Write-Output $Line }
function Get-TeamViewerID { $RegistryPaths=@("HKLM:\SOFTWARE\WOW6432Node\TeamViewer","HKLM:\SOFTWARE\TeamViewer"); foreach($RegistryPath in $RegistryPaths){try{if(Test-Path $RegistryPath){$Registry=Get-ItemProperty -Path $RegistryPath -ErrorAction SilentlyContinue;if($null -ne $Registry.ClientID){return [string]$Registry.ClientID}}}catch{}} return $null }
New-Item -Path $LocalPath -ItemType Directory -Force|Out-Null
Write-Log "===== INÍCIO GPO TEAMVIEWER ====="
if(-not(Test-Path $MsiPath)){Write-Log "ERRO: MSI não encontrado: $MsiPath";Set-Content -Path $ErrorFlag -Value "MSI_NOT_FOUND" -Force;exit 10}
$InstalledTeamViewer=Get-ItemProperty "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*","HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue|Where-Object{$_.DisplayName -like "*TeamViewer*"}|Select-Object -First 1
if($InstalledTeamViewer){Write-Log "TEAMVIEWER_JA_INSTALADO";$TeamViewerID=$null;for($i=1;$i -le 12;$i++){$TeamViewerID=Get-TeamViewerID;if($TeamViewerID){break};Start-Sleep -Seconds 5};if($TeamViewerID){Write-Log "TEAMVIEWER_ID=$TeamViewerID";Write-Log "STATUS=JA_INSTALADO";Set-Content -Path $SuccessFlag -Value "COMPUTERNAME=$ComputerName`r`nTEAMVIEWER_ID=$TeamViewerID`r`nSTATUS=JA_INSTALADO" -Force;exit 0}}
$MsiArguments="/i `"$MsiPath`" /qn /norestart /l*v `"$LocalMsiLog`""
Write-Log "INSTALACAO_INICIADA"
try{$Process=Start-Process -FilePath "msiexec.exe" -ArgumentList $MsiArguments -Wait -PassThru -WindowStyle Hidden;$MsiExitCode=$Process.ExitCode}catch{Write-Log "ERRO_AO_EXECUTAR_MSI: $($_.Exception.Message)";Set-Content -Path $ErrorFlag -Value "MSIEXEC_EXCEPTION" -Force;exit 20}
Write-Log "MSI_EXITCODE=$MsiExitCode"
if($MsiExitCode -notin @(0,3010,1641)){Write-Log "STATUS=ERRO";Set-Content -Path $ErrorFlag -Value "MSI_EXITCODE=$MsiExitCode" -Force;exit $MsiExitCode}
$ServiceFound=$false
for($i=1;$i -le 12;$i++){$TeamViewerServices=Get-Service -ErrorAction SilentlyContinue|Where-Object{$_.Name -like "*TeamViewer*" -or $_.DisplayName -like "*TeamViewer*"};if($TeamViewerServices){$ServiceFound=$true;foreach($Service in $TeamViewerServices){Write-Log "SERVICO=$($Service.Name)";Write-Log "SERVICO_STATUS=$($Service.Status)"};break};Start-Sleep -Seconds 5}
if(-not $ServiceFound){Write-Log "ERRO: serviço do TeamViewer não localizado.";Set-Content -Path $ErrorFlag -Value "SERVICE_NOT_FOUND" -Force;exit 30}
$TeamViewerID=$null
for($i=1;$i -le 24;$i++){$TeamViewerID=Get-TeamViewerID;if($TeamViewerID){break};Start-Sleep -Seconds 5}
if(-not $TeamViewerID){Write-Log "ERRO: TeamViewer instalado, mas ClientID não localizado.";Set-Content -Path $ErrorFlag -Value "TEAMVIEWER_ID_NOT_FOUND" -Force;exit 40}
Write-Log "TEAMVIEWER_ID=$TeamViewerID"
$FinalCheck=Get-ItemProperty "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*","HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue|Where-Object{$_.DisplayName -like "*TeamViewer*"}|Select-Object -First 1
if(-not $FinalCheck){Write-Log "ERRO: validação final falhou.";Set-Content -Path $ErrorFlag -Value "FINAL_VALIDATION_FAILED" -Force;exit 50}
Write-Log "STATUS=SUCESSO";if($FinalCheck.DisplayVersion){Write-Log "VERSAO=$($FinalCheck.DisplayVersion)"}
Set-Content -Path $SuccessFlag -Value "COMPUTERNAME=$ComputerName`r`nTEAMVIEWER_ID=$TeamViewerID`r`nSTATUS=SUCESSO" -Force
Write-Log "===== TEAMVIEWER FINALIZADO ====="
exit 0
