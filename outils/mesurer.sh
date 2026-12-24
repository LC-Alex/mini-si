#!/usr/bin/env bash
# Fait UN essai de mesure et ajoute sa ligne à docs/mesures.csv, même s'il est raté.
# À lancer en root sur Proxmox :
#   mesurer.sh horloge   compare l'heure de dc01 et pc01 à celle de Proxmox, sans rien mesurer
#   mesurer.sh compte    crée le compte test.mesure (règle 60109)
#   mesurer.sh groupe    l'ajoute au groupe Administrateurs, puis le retire (règle 60154)
#   mesurer.sh fichier   modifie un fichier de /srv/partage (règle 550)
#   mesurer.sh erreur    tape un mot de passe faux à l'écran de connexion de pc01 (règle 60122)
#   mesurer.sh partage   vide /srv/partage, puis restaure la sauvegarde
set -euo pipefail
ICI="$(cd "$(dirname "$0")/.." && pwd)"
CSV="$ICI/docs/mesures.csv"
ATTENTE="${ATTENTE:-120}" # secondes avant de conclure « non détecté »
DC01=110 SRV01=111 PC01=120 ADM01=130 WAZUH01=131

arreter() { echo "$1" >&2; exit 1; }
heure() { date +%Y-%m-%dT%H:%M:%S.%3N%:z; }

# Environnement fixé : Ansible refuse de démarrer sans une langue en UTF-8.
ct() { pct exec "$1" -- env HOME=/root LC_ALL=C.UTF-8 PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin "${@:2}"; }

# « qm guest exec » réussit même si la commande échoue dans Windows : le vrai code est dans le JSON.
windows() {
  qm guest exec "$1" --timeout 120 -- powershell.exe -NoProfile -Command "\$ErrorActionPreference='Stop'; $2" |
    python3 -c 'import json, sys
r = json.load(sys.stdin)
print(r.get("out-data", "").strip())
print(r.get("err-data", "").strip(), file=sys.stderr)
sys.exit(r.get("exitcode") != 0)'
}

# Les conteneurs partagent l'horloge de Proxmox : seules les VM Windows peuvent s'en écarter.
verifier_horloge() {
  local avant ici
  avant="$(date +%s)"
  ici="$(windows "$1" '[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()')" || arreter "La VM $1 ne répond pas"
  # Son heure doit tomber entre le début et la fin de la question, à 2 secondes près.
  if [ "$ici" -lt $((avant - 2)) ] || [ "$ici" -gt $(($(date +%s) + 2)) ]; then
    arreter "Horloge de la VM $1 décalée d'environ $((ici - avant)) s : la corriger avant de mesurer"
  fi
  echo "Horloge de la VM $1 correcte"
}

# noter TYPE EVENEMENT DELAI FICHIERS_PERDUS REMARQUE (sans virgule)
noter() {
  local essai
  essai=$(($(grep -c "^[^,]*,$1,$2," "$CSV" || true) + 1))
  echo "$(heure),$1,$2,$essai,$3,$4,$5" >> "$CSV"
  tail -n 1 "$CSV"
}

# chercher DEPUIS AGENT REGLE : affiche le délai, ou rien si l'alerte n'arrive pas.
chercher() {
  local sortie fin=$((SECONDS + ATTENTE))
  while true; do
    sortie="$(ct $WAZUH01 python3 /root/chercher_alerte.py --depuis "$1" --agent "$2" --regle "$3")" || true
    case "$sortie" in
      "Détecté en "*) sortie="${sortie#Détecté en }"; echo "${sortie%% *}"; return 0 ;;
      "Non détecté") ;;
      *) return 1 ;; # panne de la recherche, à ne pas confondre avec une alerte absente
    esac
    [ $SECONDS -lt $fin ] || return 0
    sleep 2
  done
}

# mesurer_alerte EVENEMENT AGENT REGLE REMARQUE COMMANDE...
mesurer_alerte() {
  local depuis delai="" remarque="$4" code=0
  depuis="$(heure)"
  if ! "${@:5}"; then remarque="action en échec" code=1
  elif ! delai="$(chercher "$depuis" "$2" "$3")"; then remarque="recherche en échec" code=1
  elif [ -z "$delai" ]; then remarque="non détecté en $ATTENTE s"; fi
  noter alerte "$1" "$delai" "" "$remarque"
  return $code
}

supprimer_compte() {
  windows $DC01 "Get-ADUser -Filter {SamAccountName -eq 'test.mesure'} | Remove-ADUser -Confirm:\$false" ||
    echo "ATTENTION : supprimer test.mesure à la main sur dc01" >&2
}
creer_compte() { windows $DC01 "New-ADUser -Name test.mesure -SamAccountName test.mesure -Enabled \$false"; }

preparer_dc01() {
  verifier_horloge $DC01
  supprimer_compte
  # « trap » : le compte disparaît aussi après une erreur ou un Ctrl+C.
  trap supprimer_compte EXIT
}

verifier_labo() { ct $ADM01 sh -c 'cd /root/mini-si/ansible && ansible-playbook verifier.yml'; }
empreintes() { ct $SRV01 sh -c 'cd /srv/partage && find . -type f -exec sha256sum {} + | sort'; }

mesurer_partage() {
  local temoin avant apres debut delai="" perdus="" remarque=""
  [ "$(ct $SRV01 hostname)" = srv01 ] || arreter "Le conteneur $SRV01 n'est pas srv01 : refus"
  verifier_labo || arreter "verifier.yml échoue déjà avant la panne : refus"
  temoin="$(heure)"
  ct $SRV01 tee /srv/partage/temoin.txt <<< "$temoin"
  ct $ADM01 mini-si-sauvegarder
  # Relire le témoin dans la sauvegarde prouve qu'elle est récente et lisible.
  [ "$(ct $ADM01 env XDG_CACHE_HOME=/var/cache restic -r /var/backups/mini-si/restic --password-file /etc/mini-si/restic.mdp \
    dump --host srv01 --tag mini-si latest /temoin.txt)" = "$temoin" ] || arreter "Pas de sauvegarde récente : refus"
  avant="$(empreintes)"

  echo "Si le script s'interrompt ici : pct exec $ADM01 -- /usr/local/sbin/mini-si-restaurer"
  debut=$SECONDS
  if ct $SRV01 find /srv/partage -mindepth 1 -delete && ct $ADM01 mini-si-restaurer && verifier_labo; then
    delai=$((SECONDS - debut))
  else
    remarque="remise en route en échec"
  fi
  if apres="$(empreintes)"; then
    perdus="$(comm -23 <(echo "$avant") <(echo "$apres") | wc -l)"
  else
    remarque="comparaison des fichiers impossible"
  fi
  noter panne partage-vide "$delai" "$perdus" "$remarque"
  [ -z "$remarque" ]
}

ACTION="${1:-}"
case "$ACTION" in compte | groupe | fichier | erreur) pct push $WAZUH01 "$ICI/outils/chercher_alerte.py" /root/chercher_alerte.py ;; esac
case "$ACTION" in
  horloge) verifier_horloge $DC01; verifier_horloge $PC01 ;;
  compte)
    preparer_dc01
    mesurer_alerte compte-cree dc01 60109 "lancement de PowerShell compris" creer_compte ;;
  groupe)
    preparer_dc01
    creer_compte
    # Par le SID : le nom du groupe change avec la langue de Windows.
    mesurer_alerte groupe-ajout dc01 60154 "lancement de PowerShell compris" \
      windows $DC01 "Add-ADGroupMember -Identity S-1-5-32-544 -Members test.mesure"
    mesurer_alerte groupe-retrait dc01 60154 "lancement de PowerShell compris" \
      windows $DC01 "Remove-ADGroupMember -Identity S-1-5-32-544 -Members test.mesure -Confirm:\$false" ;;
  fichier)
    # Wazuh doit déjà connaître le fichier, sinon il signale un ajout (554) et non une modification (550).
    if ! ct $SRV01 test -e /srv/partage/mesure.txt; then
      DEPUIS="$(heure)"
      ct $SRV01 touch /srv/partage/mesure.txt
      [ -n "$(chercher "$DEPUIS" srv01 554)" ] || arreter "Wazuh n'a pas vu la création de mesure.txt : surveillance à vérifier"
    fi
    mesurer_alerte fichier-modifie srv01 550 "" ct $SRV01 sh -c 'date +%s.%N >> /srv/partage/mesure.txt' ;;
  erreur)
    qm sendkey $PC01 ctrl-alt-delete # affiche le champ du mot de passe
    sleep "${PAUSE:-5}"
    for TOUCHE in f a u x; do qm sendkey $PC01 $TOUCHE; done
    # Une seule erreur par essai : le compte se verrouille à 10.
    mesurer_alerte mot-de-passe-faux pc01 60122 "tapé au clavier par Proxmox" qm sendkey $PC01 ret
    sleep "${PAUSE:-5}"
    qm sendkey $PC01 ret ;; # ferme le message d'erreur
  partage) mesurer_partage ;;
  *) arreter "Action attendue : horloge, compte, groupe, fichier, erreur ou partage" ;;
esac
