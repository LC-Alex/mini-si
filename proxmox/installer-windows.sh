#!/usr/bin/env bash
# Usage : installer-windows.sh installer dc01|pc01   puis   installer-windows.sh finir dc01|pc01
# À lancer en root sur Proxmox, depuis le dossier du projet, après « terraform apply ».
set -euo pipefail
ACTION="${1:-}" NOM="${2:-}"
case "$NOM" in dc01) ID=110 INDEX=1 ;; pc01) ID=120 INDEX=2 ;; *) echo "Nom attendu : dc01 ou pc01" >&2; exit 1 ;; esac
ICI="$(cd "$(dirname "$0")/.." && pwd)"
ISO="${DOSSIER_ISO:-/var/lib/vz/template/iso}"
[ "$(qm config "$ID" | awk '$1=="name:" {print $2}')" = "$NOM" ] || { echo "La VM $ID n'est pas $NOM : arrêt" >&2; exit 1; }

case "$ACTION" in
  installer)
    for f in windows-server-2022.iso virtio-win.iso; do [ -s "$ISO/$f" ] || { echo "Manque $ISO/$f" >&2; exit 1; }; done
    # Garde-fou : ne jamais réinstaller par-dessus un Windows déjà en place.
    [ ! -e "/root/mini-si/$NOM.installe" ] || { echo "$NOM est déjà installé" >&2; exit 1; }
    # « bash » : le droit d'exécution se perd en copiant le dépôt depuis Windows.
    bash "$ICI/proxmox/iso-reponse.sh" "$NOM" "$INDEX" "$ICI/windows" "$ISO"
    qm set "$ID" --ide0 local:iso/windows-server-2022.iso,media=cdrom --ide1 local:iso/virtio-win.iso,media=cdrom \
      --ide2 "local:iso/reponse-$NOM.iso,media=cdrom" --boot 'order=sata0;ide0'
    qm start "$ID"
    echo "Installation lancée. Sur un disque dur, compter jusqu'à deux heures."
    for _ in $(seq 180); do
      # L'agent répond avant la fin du premier script : attendre le fichier que celui-ci crée en dernier.
      if qm guest exec "$ID" -- cmd /c 'if not exist C:\mini-si\pret exit 1' 2>/dev/null | grep -q '"exitcode" : 0'; then touch "/root/mini-si/$NOM.installe"; echo "$NOM répond"; exit 0; fi
      sleep 60
    done
    echo "Pas de réponse après 3 heures : regarder l'écran dans Proxmox" >&2; exit 1 ;;
  finir)
    [ -e "/root/mini-si/$NOM.installe" ] || { echo "$NOM n'est pas encore installé" >&2; exit 1; }
    qm shutdown "$ID" --timeout 600
    qm set "$ID" --delete ide0,ide1,ide2 --boot order=sata0
    rm -f "$ISO/reponse-$NOM.iso"
    qm start "$ID"; echo "ISO retirées, réponse supprimée" ;;
  *) echo "Action attendue : installer ou finir" >&2; exit 1 ;;
esac
