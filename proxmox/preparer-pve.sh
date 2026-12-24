#!/usr/bin/env bash
# À lancer une fois en root sur Proxmox VE. Peut être relancé sans risque.
# Prépare : réseau du labo, images vérifiées, compte limité pour Terraform.
set -euo pipefail
if [ "$(id -u)" != 0 ] || ! command -v pveum >/dev/null; then echo "À lancer en root sur Proxmox" >&2; exit 1; fi
STOCKAGE_IMAGES="${STOCKAGE_IMAGES:-local}"
STOCKAGE_VM="${STOCKAGE_VM:-local}"
NOEUD="$(hostname)"
SECRETS=/root/mini-si; install -d -m 700 "$SECRETS"

# Pont sans carte physique : le trafic du labo ne sort que par OPNsense.
if ! ip link show vmbr1 >/dev/null 2>&1; then
  pvesh create "/nodes/$NOEUD/network" --iface vmbr1 --type bridge --autostart 1 \
    --bridge_vlan_aware 1 --comments "mini-si (VLAN 10, 20, 30)"
  # Une adresse dans la zone admin : le PC atteint adm01 et OPNsense en rebondissant sur Proxmox.
  pvesh create "/nodes/$NOEUD/network" --iface vmbr1.30 --type vlan --autostart 1 \
    --vlan-raw-device vmbr1 --vlan-id 30 --cidr 10.10.30.2/24
  pvesh set "/nodes/$NOEUD/network"
fi

pvesm set "$STOCKAGE_IMAGES" --content images,rootdir,iso,vztmpl,backup,import
pveam update >/dev/null
MODELE="$(pveam available --section system | awk '$2 ~ /^ubuntu-24\.04-standard/ {m=$2} END {print m}')"
[ -n "$MODELE" ] || { echo "Modèle Ubuntu 24.04 introuvable" >&2; exit 1; }
pveam list "$STOCKAGE_IMAGES" | grep -F "$MODELE" >/dev/null || pveam download "$STOCKAGE_IMAGES" "$MODELE"

# Droits limités au labo : pas de rôle Administrator.
ROLE="VM.Allocate,VM.Audit,VM.PowerMgmt,VM.Console,VM.Config.Disk,VM.Config.CDROM,VM.Config.CPU,VM.Config.Memory,VM.Config.Network,VM.Config.HWType,VM.Config.Options,VM.Config.Cloudinit,VM.GuestAgent.Audit,Datastore.AllocateSpace,Datastore.Audit,Pool.Allocate,Pool.Audit,SDN.Use,SDN.Audit,Sys.Audit"
if pveum role list --output-format json | grep -F '"MiniSI"' >/dev/null; then pveum role modify MiniSI --privs "$ROLE"
else pveum role add MiniSI --privs "$ROLE"; fi
pveum pool list --output-format json | grep -F '"mini-si"' >/dev/null || pveum pool add mini-si
pveum user list --output-format json | grep -F '"terraform@pve"' >/dev/null || pveum user add terraform@pve
for chemin in /pool/mini-si "/storage/$STOCKAGE_VM" "/storage/$STOCKAGE_IMAGES" /sdn/zones/localnetwork "/nodes/$NOEUD"; do
  pveum acl modify "$chemin" --users terraform@pve --roles MiniSI
done
if [ ! -s "$SECRETS/jeton" ]; then
  umask 077
  pveum user token add terraform@pve mini-si --privsep 0 --output-format json \
    | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["full-tokenid"]+"="+d["value"])' > "$SECRETS/jeton"
fi
echo "Prêt. Modèle LXC : $STOCKAGE_IMAGES:vztmpl/$MODELE"
echo "Jeton Terraform dans $SECRETS/jeton (ne pas l'afficher)"
