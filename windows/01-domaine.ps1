# À lancer sur dc01. Peut être relancé sans risque.
# Le mot de passe de récupération arrive par la variable d'environnement DSRM_PW.
$ErrorActionPreference = 'Stop'
if ((Get-CimInstance Win32_ComputerSystem).DomainRole -ge 4) { 'Déjà contrôleur de domaine'; exit 0 }
if ([string]::IsNullOrWhiteSpace($env:DSRM_PW)) { throw 'DSRM_PW est vide' }
if ($env:COMPUTERNAME -ne 'DC01') { throw 'Renommer la machine en DC01 et la redémarrer avant ce script' }

Install-WindowsFeature AD-Domain-Services -IncludeManagementTools | Out-Null
$mdp = ConvertTo-SecureString $env:DSRM_PW -AsPlainText -Force
Install-ADDSForest -DomainName 'mini-si.test' -DomainNetbiosName 'MINISI' -InstallDns `
  -SafeModeAdministratorPassword $mdp -NoRebootOnCompletion -Force | Out-Null
'Domaine installé : redémarrage nécessaire'
