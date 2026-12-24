# À lancer sur pc01. Le mot de passe d'un compte autorisé arrive par JOIN_PW.
param([string]$Compte = 'MINISI\Administrateur')
$ErrorActionPreference = 'Stop'
if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) { 'Déjà dans le domaine'; exit 0 }
if ([string]::IsNullOrWhiteSpace($env:JOIN_PW)) { throw 'JOIN_PW est vide' }
$cred = [pscredential]::new($Compte, (ConvertTo-SecureString $env:JOIN_PW -AsPlainText -Force))
Add-Computer -DomainName 'mini-si.test' -Credential $cred -Force
'Poste joint : redémarrage nécessaire'
