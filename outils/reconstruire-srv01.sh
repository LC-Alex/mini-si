#!/usr/bin/env bash
# DÉTRUIT srv01, le recrée et mesure le délai jusqu'à ce que tout remarche. Un appel = un essai.
# À lancer depuis le PC, dans Git Bash : PVE=root@ADRESSE outils/reconstruire-srv01.sh
set -euo pipefail
cd "$(dirname "$0")/.."
: "${PVE:?donner PVE=root@ADRESSE}"
PLAN="$(mktemp)"
trap 'rm -f "$PLAN"' EXIT
PROXMOX_VE_API_TOKEN="$(ssh -o BatchMode=yes "$PVE" cat /root/mini-si/jeton)"
export PROXMOX_VE_API_TOKEN

pve() { ssh -o BatchMode=yes "$PVE" "$@"; }
adm01() { pve "pct exec 130 -- env HOME=/root LC_ALL=C.UTF-8 PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin $*"; }
jouer() { adm01 "sh -c 'cd /root/mini-si/ansible && ansible-playbook $*'"; }
empreintes() { pve "pct exec 111 -- sh -c 'cd /srv/partage && find . -type f -exec sha256sum {} + | sort'"; }

jouer verifier.yml > /dev/null || { echo "verifier.yml échoue déjà : refus" >&2; exit 1; }
temoin="$(date +%Y-%m-%dT%H:%M:%S%:z)"
pve "pct exec 111 -- tee /srv/partage/temoin.txt" <<< "$temoin"
adm01 mini-si-sauvegarder
# Relire le témoin dans la sauvegarde prouve qu'elle est récente et lisible.
[ "$(adm01 env XDG_CACHE_HOME=/var/cache restic -r /var/backups/mini-si/restic --password-file /etc/mini-si/restic.mdp \
  dump --host srv01 --tag mini-si latest /temoin.txt)" = "$temoin" ] || { echo "Pas de sauvegarde récente : refus" >&2; exit 1; }
avant="$(empreintes)"

terraform -chdir=terraform plan -no-color -input=false -out="$PLAN" \
  '-replace=proxmox_virtual_environment_container.linux["srv01"]' | grep -E '^  # |^Plan:'
# Le plan enregistré ne doit toucher que srv01.
terraform -chdir=terraform show -json "$PLAN" | python -c 'import json, sys
touches = [r["address"] for r in json.load(sys.stdin)["resource_changes"] if r["change"]["actions"] not in (["no-op"], ["read"])]
sys.exit(touches != ["proxmox_virtual_environment_container.linux[\"srv01\"]"])' || { echo "Le plan touche autre chose que srv01 : refus" >&2; exit 1; }

# Guillemets simples voulus : les variables sont lues sur Proxmox, pas sur le PC.
# shellcheck disable=SC2016
reconstruire() {
  terraform -chdir=terraform apply -no-color -input=false "$PLAN" | tail -n 3 &&
  # La nouvelle machine a une nouvelle clé SSH. On la lit par Proxmox et non par le réseau, pour être sûr que c'est la bonne.
  pve 'set -e
    for _ in $(seq 60); do pct exec 111 -- test -s /etc/ssh/ssh_host_ed25519_key.pub && break; sleep 1; done
    cle="$(pct exec 111 -- cut -d" " -f1,2 /etc/ssh/ssh_host_ed25519_key.pub)"; [ -n "$cle" ]
    # fw01 retient 20 minutes la carte réseau de l ancien srv01. Ce ping, même bloqué, lui montre la nouvelle.
    pct exec 111 -- ping -c 1 -W 2 10.10.10.1 >/dev/null || true
    pct exec 130 -- ssh-keygen -f /root/.ssh/known_hosts -R 10.10.10.20
    echo "10.10.10.20 $cle" | pct exec 130 -- tee -a /root/.ssh/known_hosts >/dev/null
    # Wazuh refuse un nouvel agent qui porte le nom d un agent récent : retirer l ancien.
    id="$(pct exec 131 -- /var/ossec/bin/agent_control -l | sed -n "s/.*ID: \([0-9]*\), Name: srv01,.*/\1/p")"
    [ -z "$id" ] || pct exec 131 -- /var/ossec/bin/manage_agents -r "$id"' &&
  jouer site.yml --limit srv01 &&
  adm01 mini-si-restaurer || return 1
  # L'agent met quelques secondes à se déclarer actif.
  for _ in $(seq 12); do jouer verifier.yml > /dev/null && return 0; sleep 5; done
  return 1
}

debut=$SECONDS delai="" perdus="" remarque=""
if reconstruire; then delai=$((SECONDS - debut)); else remarque="remise en route en échec"; fi
if apres="$(empreintes)"; then perdus="$(comm -23 <(echo "$avant") <(echo "$apres") | wc -l)"; fi
essai=$(($(grep -c '^[^,]*,panne,srv01-recree,' docs/mesures.csv || true) + 1))
echo "$temoin,panne,srv01-recree,$essai,$delai,$perdus,$remarque" | tee -a docs/mesures.csv
[ -z "$remarque" ]
