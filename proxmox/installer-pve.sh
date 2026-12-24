#!/usr/bin/env bash
# Transforme une Debian 13 neuve en Proxmox VE 9. À lancer en root, étape par étape :
#   installer-pve.sh noyau ADRESSE/MASQUE PASSERELLE   puis redémarrer
#   installer-pve.sh paquets                           puis redémarrer
# Procédure : https://pve.proxmox.com/wiki/Install_Proxmox_VE_on_Debian_13_Trixie
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
# shellcheck source=/dev/null
. "${OS_RELEASE:-/etc/os-release}"
if [ "$(id -u)" != 0 ] || [ "${VERSION_CODENAME:-}" != trixie ]; then echo "Il faut Debian 13, en root" >&2; exit 1; fi
EMPREINTE=136673be77aba35dcce385b28737689ad64fd785a797e57897589aed08db6e45
CLE=/usr/share/keyrings/proxmox-archive-keyring.gpg

case "${1:-}" in
  noyau)
    ADRESSE="${2:?adresse, par exemple 192.168.80.10/24}" PASSERELLE="${3:?passerelle}"
    [[ "$ADRESSE" =~ ^[0-9.]+/[0-9]+$ && "$PASSERELLE" =~ ^[0-9.]+$ ]] || { echo "Adresse invalide" >&2; exit 1; }
    CARTE="$(ip -o route show default | awk 'NR==1 {for (i=1;i<NF;i++) if ($i=="dev") print $(i+1)}')"
    if [ "$CARTE" = vmbr0 ]; then echo "Pont déjà en place"; else
      [ -n "$CARTE" ] || { echo "Carte réseau introuvable" >&2; exit 1; }
      [ -f /root/interfaces.origine ] || cp /etc/network/interfaces /root/interfaces.origine
      # Le nom de la machine doit donner sa vraie adresse, sinon Proxmox ne démarre pas.
      sed -i '/^127\.0\.1\.1/d; /pve\.mini-si\.test/d' /etc/hosts
      echo "${ADRESSE%/*} pve.mini-si.test pve" >> /etc/hosts
      hostnamectl set-hostname pve
      cat > /etc/network/interfaces <<EOF
auto lo
iface lo inet loopback

iface $CARTE inet manual

auto vmbr0
iface vmbr0 inet static
        address $ADRESSE
        gateway $PASSERELLE
        bridge-ports $CARTE
        bridge-stp off
        bridge-fd 0

source /etc/network/interfaces.d/*
EOF
    fi
    apt-get update -q && apt-get install -y -q curl ca-certificates
    curl -fsSL -o /tmp/pve.gpg https://enterprise.proxmox.com/debian/proxmox-archive-keyring-trixie.gpg
    echo "$EMPREINTE  /tmp/pve.gpg" | sha256sum -c -
    install -m 644 /tmp/pve.gpg "$CLE"
    printf 'Types: deb\nURIs: http://download.proxmox.com/debian/pve\nSuites: trixie\nComponents: pve-no-subscription\nSigned-By: %s\n' "$CLE" \
      > /etc/apt/sources.list.d/pve-install-repo.sources
    apt-get update -q && apt-get full-upgrade -y -q
    # bridge-utils : le pont doit marcher dès le prochain démarrage.
    apt-get install -y -q bridge-utils proxmox-default-kernel
    echo "Étape 1 finie : redémarrer" ;;
  paquets)
    [[ "$(uname -r)" == *-pve ]] || { echo "Redémarrer d'abord sur le noyau Proxmox" >&2; exit 1; }
    # L'adresse est fixe : plus aucun client DHCP n'écrit le DNS. La passerelle NAT de VMware en fait office.
    grep -q '^nameserver' /etc/resolv.conf || echo "nameserver $(ip route show default | awk '{print $3; exit}')" >> /etc/resolv.conf
    echo "postfix postfix/main_mailer_type select Local only" | debconf-set-selections
    echo "postfix postfix/mailname string pve.mini-si.test" | debconf-set-selections
    apt-get install -y -q proxmox-ve postfix open-iscsi chrony
    # Un seul service règle l'heure : VMware et chrony ensemble la font sauter et faussent les mesures.
    if command -v vmware-toolbox-cmd >/dev/null; then vmware-toolbox-cmd timesync disable; fi
    apt-get remove -y -q linux-image-amd64 'linux-image-6.12*' os-prober || true
    update-grub
    # Ce dépôt demande un abonnement : sans lui, chaque mise à jour échouerait.
    if [ -f /etc/apt/sources.list.d/pve-enterprise.sources ]; then
      mv /etc/apt/sources.list.d/pve-enterprise.sources /root/pve-enterprise.sources.inactif
    fi
    apt-get update -q
    [ -e /dev/kvm ] || { echo "/dev/kvm absent : la virtualisation imbriquée ne marche pas" >&2; exit 1; }
    pveversion; echo "Étape 2 finie : redémarrer" ;;
  *) echo "Étape attendue : noyau ou paquets" >&2; exit 1 ;;
esac
