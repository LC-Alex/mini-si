# Crée les OU, les groupes et les utilisateurs du CSV. Peut être relancé sans risque.
param([string]$Csv = "$PSScriptRoot\utilisateurs.csv")
$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$racine = (Get-ADDomain).DistinguishedName

function Add-OU([string]$Nom, [string]$Parent) {
  if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$Nom'" -SearchBase $Parent -SearchScope OneLevel)) {
    New-ADOrganizationalUnit -Name $Nom -Path $Parent
  }
}
Add-OU 'MINI-SI' $racine
$base = "OU=MINI-SI,$racine"
Add-OU 'Utilisateurs' $base
Add-OU 'Groupes' $base

foreach ($u in Import-Csv -Path $Csv -Encoding UTF8) {
  $groupe = "G_$($u.service)"
  if (-not (Get-ADGroup -Filter "Name -eq '$groupe'")) {
    New-ADGroup -Name $groupe -GroupScope Global -Path "OU=Groupes,$base"
  }
  if (-not (Get-ADUser -Filter "SamAccountName -eq '$($u.identifiant)'")) {
    # Compte désactivé et sans mot de passe : l'admin l'active quand il en a besoin.
    New-ADUser -Name "$($u.prenom) $($u.nom)" -GivenName $u.prenom -Surname $u.nom `
      -SamAccountName $u.identifiant -UserPrincipalName "$($u.identifiant)@mini-si.test" `
      -Path "OU=Utilisateurs,$base" -Enabled $false
  }
  Add-ADGroupMember -Identity $groupe -Members $u.identifiant
}

# Politique du domaine : longueur d'abord, verrouillage après 10 essais.
Set-ADDefaultDomainPasswordPolicy -Identity (Get-ADDomain).DNSRoot -MinPasswordLength 14 `
  -ComplexityEnabled $true -LockoutThreshold 10 -LockoutDuration '00:15:00' -LockoutObservationWindow '00:15:00'
# dc01 est le DNS du domaine : les noms qu'il ne connaît pas (Internet) partent vers 1.1.1.1.
Set-DnsServerForwarder -IPAddress 1.1.1.1
# Tout le domaine prend l'heure de dc01 : il la lit lui-même sur Internet. 0x8 = simple client.
w32tm /config /manualpeerlist:'fr.pool.ntp.org,0x8' /syncfromflags:manual /reliable:yes /update | Out-Null
if ($LASTEXITCODE) { throw 'Réglage de l''heure refusé' }
"Utilisateurs : $((Get-ADUser -Filter * -SearchBase "OU=Utilisateurs,$base" | Measure-Object).Count)"
