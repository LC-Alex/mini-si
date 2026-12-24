---
name: proxmox
description: Installe Proxmox VE dans VMware avec les outils vmws, le prépare et crée les machines de mini-si avec Terraform. À utiliser pour les phases 0 à 2 ou si une machine ne démarre plus.
---

# Proxmox et machines

## 1. La VM Proxmox, dans VMware

Alex a choisi : Proxmox tourne dans VMware, sur ce PC. Charger le skill `vm-vmware` et passer par les outils `vmws`. Ne pas piloter la fenêtre de VMware. S'ils manquent, demander à Alex de lancer `installer.ps1` dans `vmware-pilote`, puis de redémarrer l'application.

On installe Debian 13 sans intervention avec `vmws`, puis Proxmox par-dessus : personne n'a d'installateur à suivre.

1. `outils/garde-fou.ps1 -RamMo 12288 -DisqueGo 90`. S'il manque de la RAM, lister les VM allumées et demander à Alex lesquelles éteindre.
2. Lire l'état de VBS **avant** de créer quoi que ce soit :

```powershell
Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard | Select-Object VirtualizationBasedSecurityStatus
```

`2` veut dire active : VMware ne pourra sans doute pas donner la virtualisation à Proxmox. **Ne rien désactiver sans l'accord d'Alex.** C'est une protection de Windows, et WSL 2 et Docker Desktop cesseraient de marcher. Lui expliquer, chercher la procédure à jour de Microsoft et de Broadcom, et noter comment revenir en arrière.

3. `vm_create(system="debian", name="pve", project="mini-si", memory_mb=12288, cpus=4, disk_gb=90)` avec l'ISO netinst de Debian 13, carte en `nat`. Vérifier les paramètres exacts de l'outil. Dossier : celui du garde-fou. Vérifier le chemin réel avec `vm_info` : jamais sur C:.
4. Fin d'installation : `vm_stop`, `vm_finish`. VM éteinte, ajouter `vhv.enable = "TRUE"` au `.vmx`, en gardant une copie du fichier. `vmws` n'a pas d'outil pour ce réglage.
5. `vm_start`, puis dans `guest_exec` : `grep -c vmx /proc/cpuinfo` doit donner plus de 0. Snapshot `debian-propre`, VM éteinte.
6. Lire la plage DHCP et la passerelle de VMnet8. Choisir une adresse fixe hors de cette plage. Copier `installer-pve.sh` avec `guest_copy_to`, puis, en `background=true` :

```bash
bash /root/installer-pve.sh noyau ADRESSE/24 PASSERELLE   # puis vm_reset
bash /root/installer-pve.sh paquets                       # puis vm_reset
```

Si le réseau ne revient pas, `guest_exec` marche toujours : l'original est dans `/root/interfaces.origine`.

7. Supprimer le snapshot `debian-propre` quand Proxmox répond, avec l'accord d'Alex : il prend de la place.

## 2. Préparer

1. Mettre la clé SSH publique du PC sur Proxmox avec `guest_exec`. Lire son empreinte de la même façon.
2. Le mot de passe `root` créé par `vmws` peut être court : demander à Alex d'en choisir un long, dans la console, puis de mettre à jour le coffre. Il ouvre aussi l'interface web de Proxmox.
3. Copier le dépôt dans `/root/projet-mini-si`, lancer `proxmox/preparer-pve.sh` deux fois.
4. ISO dans `/var/lib/vz/template/iso` : `windows-server-2022.iso` et `virtio-win.iso`. Les copier par `scp`.
5. OPNsense : image **nano** amd64, vérifier l'empreinte, décompresser, puis `qemu-img convert -O qcow2` vers `/var/lib/vz/import/opnsense.qcow2`.

## 3. Terraform, depuis le PC

- Certificat : ajouter `/etc/pve/pve-root-ca.pem` aux autorités de l'utilisateur Windows (Alex clique « Oui »). Ne pas mettre `insecure = true`.
- Copier `terraform.tfvars.example` en `terraform.tfvars` et le remplir.
- Mettre le jeton dans la variable, sans l'afficher :

```powershell
$env:PROXMOX_VE_API_TOKEN = (ssh root@ADRESSE cat /root/mini-si/jeton).Trim()
terraform -chdir=terraform init
terraform -chdir=terraform plan
```

Si un droit manque, l'ajouter au rôle `MiniSI` dans `preparer-pve.sh`. Ne pas passer en `Administrator`.

## 4. OPNsense, premier démarrage

Alex ouvre la console de fw01 dans Proxmox. L'identifiant de départ est dans la documentation d'OPNsense.

1. Assigner : `vtnet0` = WAN, `vtnet1` = LAN, `vtnet2` = OPT1, `vtnet3` = OPT2. Pas de VLAN à créer ici : Proxmox pose déjà les étiquettes.
2. Adresses : LAN 10.10.30.1/24, OPT1 10.10.10.1/24, OPT2 10.10.20.1/24. Pas de DHCP.
3. Interface web par un tunnel : `ssh -L 8443:10.10.30.1:443 root@ADRESSE`, puis `https://localhost:8443`.
4. Changer le mot de passe. Le WAN est ici un réseau privé : décocher « Block private networks » sur WAN.
5. Créer un utilisateur réservé à l'API, avec les seuls droits du pare-feu, et télécharger sa clé.

Vérifier : `pct exec 130 -- curl -sI https://ubuntu.com` répond.

## 5. Windows

Une machine à la fois. Dans `tmux` sur Proxmox, car c'est long :

```bash
proxmox/installer-windows.sh installer dc01
proxmox/installer-windows.sh finir dc01
```

Puis la même chose pour `pc01`. Le mot de passe est dans `/root/mini-si/NOM.mdp`. Si 2 Go ne suffisent pas à l'installation, passer à 4096 avec `qm set`, puis revenir à 2048.
