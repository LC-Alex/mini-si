# Adresse fixe. dc01 : -Ip 10.10.10.10 -Passerelle 10.10.10.1 -Dns 127.0.0.1
#               pc01 : -Ip 10.10.20.10 -Passerelle 10.10.20.1 -Dns 10.10.10.10
param([Parameter(Mandatory)][string]$Ip, [Parameter(Mandatory)][string]$Passerelle, [Parameter(Mandatory)][string]$Dns)
$ErrorActionPreference = 'Stop'
$carte = Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | Select-Object -First 1
if (-not $carte) { throw 'Aucune carte réseau active' }
if (-not (Get-NetIPAddress -InterfaceIndex $carte.ifIndex -IPAddress $Ip -ErrorAction SilentlyContinue)) {
  Set-NetIPInterface -InterfaceIndex $carte.ifIndex -AddressFamily IPv4 -Dhcp Disabled
  Get-NetIPAddress -InterfaceIndex $carte.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
  Remove-NetRoute -InterfaceIndex $carte.ifIndex -DestinationPrefix '0.0.0.0/0' -Confirm:$false -ErrorAction SilentlyContinue
  New-NetIPAddress -InterfaceIndex $carte.ifIndex -IPAddress $Ip -PrefixLength 24 -DefaultGateway $Passerelle | Out-Null
}
Set-DnsClientServerAddress -InterfaceIndex $carte.ifIndex -ServerAddresses $Dns
"$($carte.Name) : $Ip"
