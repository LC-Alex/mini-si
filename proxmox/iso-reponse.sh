#!/usr/bin/env bash
# Usage : iso-reponse.sh NOM INDEX_IMAGE DOSSIER_SCRIPTS DOSSIER_ISO
#   dc01 : INDEX 1 (Standard sans bureau)   pc01 : INDEX 2 (Standard avec bureau)
# Fabrique l'ISO qui installe Windows sans question. Elle contient un mot de passe :
# la supprimer une fois Windows installé.
set -euo pipefail
NOM="${1:?nom}" INDEX="${2:?index}" SCRIPTS="${3:?scripts}" SORTIE="${4:?dossier iso}"
SECRETS="${SECRETS:-/root/mini-si}"
[[ "$NOM" =~ ^[A-Za-z0-9-]{1,15}$ && "$INDEX" =~ ^[0-9]+$ ]] || { echo "Nom ou index invalide" >&2; exit 1; }
umask 077; mkdir -p "$SECRETS"
[ -s "$SECRETS/$NOM.mdp" ] || printf 'Aa1-%s\n' "$(python3 -c 'import secrets; print(secrets.token_hex(12))')" > "$SECRETS/$NOM.mdp"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
sed -e "s/@NOM@/${NOM^^}/" -e "s/@INDEX@/$INDEX/" -e "s/@MDP@/$(cat "$SECRETS/$NOM.mdp")/" \
  "$SCRIPTS/autounattend.xml" > "$TMP/autounattend.xml"
mkdir "$TMP/mini-si"; cp "$SCRIPTS"/*.ps1 "$SCRIPTS"/*.csv "$TMP/mini-si/"
genisoimage -quiet -J -r -V MINISI -o "$SORTIE/reponse-$NOM.iso" "$TMP"
echo "Créée : $SORTIE/reponse-$NOM.iso"
