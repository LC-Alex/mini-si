# Lancé une seule fois, à la fin de l'installation de Windows.
$ErrorActionPreference = 'Stop'
Copy-Item -Path $PSScriptRoot -Destination 'C:\mini-si' -Recurse -Force
# L'agent invité permet à Proxmox d'exécuter les scripts suivants, même sans réseau.
$agent = Get-Volume | Where-Object { $_.DriveLetter -and (Test-Path "$($_.DriveLetter):\virtio-win-guest-tools.exe") } | Select-Object -First 1
if (-not $agent) { throw 'ISO virtio-win introuvable' }
Start-Process "$($agent.DriveLetter):\virtio-win-guest-tools.exe" -ArgumentList '/install', '/passive', '/norestart' -Wait
# Efface la connexion automatique et le fichier de réponse, qui contiennent le mot de passe.
Remove-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' -Name DefaultPassword, AutoAdminLogon -ErrorAction SilentlyContinue
Remove-Item 'C:\Windows\Panther\unattend.xml', 'C:\Windows\Panther\autounattend.xml' -ErrorAction SilentlyContinue
Restart-Computer -Force
