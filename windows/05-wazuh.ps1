# Installe l'agent Wazuh. La version ne doit pas dépasser celle du serveur.
param([string]$Version = '4.14.9-1', [string]$Serveur = '10.10.30.20')
$ErrorActionPreference = 'Stop'
if (-not (Get-Service WazuhSvc -ErrorAction SilentlyContinue)) {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $msi = Join-Path $env:TEMP 'wazuh-agent.msi'
  Invoke-WebRequest "https://packages.wazuh.com/4.x/windows/wazuh-agent-$Version.msi" -OutFile $msi -UseBasicParsing
  $sig = Get-AuthenticodeSignature $msi
  if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Wazuh') { throw 'Signature du paquet invalide' }
  $p = Start-Process msiexec.exe -ArgumentList '/i', "`"$msi`"", '/qn', "WAZUH_MANAGER=$Serveur" -Wait -PassThru
  if ($p.ExitCode -notin 0, 3010) { throw "Échec de l'installation : $($p.ExitCode)" }
}
Start-Service WazuhSvc
(Get-Service WazuhSvc).Status
