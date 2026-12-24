<# Choisit un disque et vérifie la RAM et la place AVANT de créer ou démarrer une VM.
   Ne modifie rien. Code 0 = feu vert, 1 = stop.
   Exemple : .\outils\garde-fou.ps1 -RamMo 12288 -DisqueGo 90 #>
param(
  [int]$RamMo = 0,
  [int]$DisqueGo = 0,
  [string]$Lettre,
  [int]$RamLibreMinMo = 6144,
  [int]$PlaceLibreMinGo = 20,
  [int]$QuotaGo = 90
)
$ErrorActionPreference = 'Stop'
$systeme = $env:SystemDrive.TrimEnd(':')
$volumes = foreach ($v in Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' -and $_.DriveLetter -ne $systeme }) {
  $num = (Get-Partition -DriveLetter $v.DriveLetter).DiskNumber
  $d = Get-PhysicalDisk | Where-Object DeviceId -eq "$num"
  [pscustomobject]@{
    Lettre = [string]$v.DriveLetter; Type = [string]$d.MediaType; Bus = [string]$d.BusType
    LibreGo = [math]::Floor($v.SizeRemaining / 1GB)
  }
}
if ($Lettre) { $volumes = $volumes | Where-Object Lettre -eq $Lettre.TrimEnd(':') }
$volumes | Format-Table -AutoSize | Out-String | Write-Output

# Disque dur interne d'abord, puis celui qui a le plus de place.
$choix = $volumes | Sort-Object @{e = { $_.Bus -eq 'USB' } }, @{e = { $_.Type -ne 'HDD' } }, @{e = 'LibreGo'; Descending = $true } | Select-Object -First 1
$stop = @()
if (-not $choix) { $stop += 'Aucun disque utilisable en dehors du disque système' }
else {
  $dossier = "$($choix.Lettre):\VM\mini-si"
  $pris = 0
  if (Test-Path $dossier) { $pris = [math]::Ceiling((Get-ChildItem $dossier -Recurse -File | Measure-Object Length -Sum).Sum / 1GB) }
  "Dossier : $dossier ($pris Go pris sur $QuotaGo)"
  if ($choix.LibreGo - $DisqueGo -lt $PlaceLibreMinGo) { $stop += "Il resterait moins de $PlaceLibreMinGo Go sur $($choix.Lettre):" }
  if ($pris + $DisqueGo -gt $QuotaGo) { $stop += "Le projet dépasserait $QuotaGo Go" }
}
$libre = [math]::Floor((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)
"RAM libre : $libre Mo"
if ($libre - $RamMo -lt $RamLibreMinMo) { $stop += "Il resterait moins de $RamLibreMinMo Mo de RAM pour Windows" }

if ($stop) { $stop | ForEach-Object { "STOP : $_" }; exit 1 }
'FEU VERT'; exit 0
