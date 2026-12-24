#!/usr/bin/env bash
# Configure fw01 (OPNsense) sans rien taper dans sa console. À lancer en root sur Proxmox, une seule fois.
# Usage : configurer-fw.sh CLE_SSH_PUBLIQUE.pub
# Au tout premier démarrage, OPNsense propose d'importer un config.xml depuis un second disque :
# on lui en donne un sur un CD, et on répond à sa question par le port série.
set -euo pipefail
export LC_ALL=C
ID=100
CLE_SSH="${1:?fichier de la clé SSH publique}"
SECRETS=/root/mini-si
IMAGE=/var/lib/vz/import/opnsense.qcow2
DISQUE="$(pvesm path "$(qm config $ID | sed -n 's/^virtio0: \([^,]*\),.*/\1/p')")"
CD=/var/lib/vz/template/iso/config-fw01.iso

[ "$(qm config $ID | awk '$1=="name:" {print $2}')" = fw01 ] || { echo "La VM $ID n'est pas fw01 : arrêt" >&2; exit 1; }
# Garde-fou : ce script remet le disque à neuf, il ne doit jamais repasser sur un pare-feu en service.
[ ! -e "$SECRETS/fw01.configure" ] || { echo "fw01 est déjà configuré" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP" "$CD"' EXIT
umask 077
install -d -m 700 "$SECRETS"

# 1. Secrets tirés au hasard, jamais affichés. OPNsense n'en reçoit que l'empreinte.
[ -s "$SECRETS/fw01.mdp" ] || openssl rand -base64 24 > "$SECRETS/fw01.mdp"
[ -s "$SECRETS/opnsense.key" ] || printf 'key=%s\nsecret=%s\n' "$(openssl rand -base64 60 | tr -d '\n')" "$(openssl rand -base64 60 | tr -d '\n')" > "$SECRETS/opnsense.key"

# 2. Certificat valable pour 10.10.30.1 : Ansible peut vérifier qu'il parle au bon pare-feu.
if [ ! -s "$SECRETS/fw01.crt" ]; then
  openssl req -x509 -newkey rsa:3072 -nodes -days 3650 -subj "/CN=mini-si CA" -keyout "$SECRETS/opnsense-ca.key" -out "$SECRETS/opnsense-ca.pem" \
    -addext "keyUsage=critical,keyCertSign,cRLSign" 2>/dev/null
  openssl req -newkey rsa:3072 -nodes -subj "/CN=fw01.mini-si.test" -keyout "$SECRETS/fw01.prv" -out "$TMP/fw01.csr" 2>/dev/null
  printf 'subjectAltName=IP:10.10.30.1,DNS:fw01.mini-si.test\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\nextendedKeyUsage=serverAuth\n' > "$TMP/ext"
  openssl x509 -req -in "$TMP/fw01.csr" -CA "$SECRETS/opnsense-ca.pem" -CAkey "$SECRETS/opnsense-ca.key" -days 825 -extfile "$TMP/ext" -out "$SECRETS/fw01.crt" 2>/dev/null
fi

# 3. La configuration. vtnet0 = Internet, vtnet1 = admin, vtnet2 = serveurs, vtnet3 = postes. Pas de DHCP.
b64() { base64 -w0 "$1"; }
CLE_API="$(sed -n 's/^key=//p' "$SECRETS/opnsense.key")"
SECRET_API="$(sed -n 's/^secret=//p' "$SECRETS/opnsense.key" | openssl passwd -6 -stdin)"
interface() { echo "<$1><enable>1</enable><if>$2</if><descr>$3</descr><ipaddr>$4</ipaddr><subnet>24</subnet></$1>"; }
mkdir -p "$TMP/cd/conf"
cat > "$TMP/cd/conf/config.xml" <<EOF
<?xml version="1.0"?>
<opnsense>
  <system>
    <hostname>fw01</hostname><domain>mini-si.test</domain>
    <dnsallowoverride>1</dnsallowoverride>
    <timezone>Europe/Paris</timezone>
    <timeservers>0.opnsense.pool.ntp.org 1.opnsense.pool.ntp.org</timeservers>
    <group><name>admins</name><description>System Administrators</description><scope>system</scope>
      <gid>1999</gid><member>0</member><priv>page-all</priv></group>
    <user><name>root</name><descr>System Administrator</descr><scope>system</scope><uid>0</uid>
      <shell>/bin/sh</shell>
      <password>$(openssl passwd -6 -stdin < "$SECRETS/fw01.mdp")</password>
      <authorizedkeys>$(b64 "$CLE_SSH")</authorizedkeys></user>
    <!-- Compte d'Ansible : seulement les règles du pare-feu, et aucun mot de passe utilisable. -->
    <user><name>ansible</name><descr>API mini-si</descr><scope>user</scope><uid>2000</uid>
      <password>*</password><priv>page-filter-api</priv>
      <apikeys>$CLE_API|$SECRET_API</apikeys></user>
    <webgui><protocol>https</protocol><ssl-certref>minisifw01</ssl-certref></webgui>
    <!-- SSH par clé seulement, et depuis la zone admin seulement. -->
    <ssh><group>admins</group><enabled>enabled</enabled><permitrootlogin>1</permitrootlogin><interfaces>lan</interfaces></ssh>
    <usevirtualterminal>1</usevirtualterminal><disableconsolemenu/>
  </system>
  <ca><refid>minisica</refid><descr>mini-si CA</descr><crt>$(b64 "$SECRETS/opnsense-ca.pem")</crt></ca>
  <cert><refid>minisifw01</refid><descr>fw01</descr><caref>minisica</caref><crt>$(b64 "$SECRETS/fw01.crt")</crt><prv>$(b64 "$SECRETS/fw01.prv")</prv></cert>
  <interfaces>
    <wan><enable>1</enable><if>vtnet0</if><descr/><ipaddr>dhcp</ipaddr></wan>
    $(interface lan vtnet1 ADMIN 10.10.30.1)
    $(interface opt1 vtnet2 SERVEURS 10.10.10.1)
    $(interface opt2 vtnet3 POSTES 10.10.20.1)
  </interfaces>
  <unbound><enable>1</enable></unbound>
  <nat><outbound><mode>automatic</mode></outbound></nat>
  <OPNsense><Firewall><Filter><rules>
    <rule><enabled>1</enabled><sequence>1</sequence><action>pass</action><quick>1</quick><interface>lan</interface>
      <direction>in</direction><ipprotocol>inet</ipprotocol><protocol>any</protocol>
      <source_net>lan</source_net><destination_net>any</destination_net><description>Admin vers tout</description></rule>
  </rules></Filter></Firewall></OPNsense>
</opnsense>
EOF
python3 -c 'import sys, xml.dom.minidom as m; m.parse(sys.argv[1])' "$TMP/cd/conf/config.xml"
genisoimage -quiet -R -J -V CONFIG -o "$CD" "$TMP/cd"

# 4. Disque remis à neuf : l'importateur ne se montre que s'il n'y a pas encore de configuration.
[ "$(qm status $ID)" = "status: stopped" ] || qm stop $ID
qemu-img convert -O qcow2 "$IMAGE" "$DISQUE"
qemu-img resize -q "$DISQUE" 16G
qm set $ID --ide2 "local:iso/$(basename "$CD"),media=cdrom" >/dev/null
qm start $ID

# 5. Répondre à l'importateur, puis attendre la fin du démarrage.
rc=0
python3 - /var/run/qemu-server/$ID.serial0 /root/fw01-demarrage.log <<'EOF' || rc=$?
import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.connect(sys.argv[1]); s.settimeout(1)
# Le lecteur CD met un temps variable à apparaître : on répète « cd0 » jusqu'au début de l'import.
etapes = [(b"configuration importer:", None), (b"blank to exit:", b" "), (b"Starting import", b"cd0\n"),
          (b"Restoring config.xml", None), (b"(ED25519)", None)]
vu, fin, relance = b"", time.time() + 600, 0
with open(sys.argv[2], "wb") as journal:
    while etapes and time.time() < fin:
        attendu, reponse = etapes[0]
        if reponse and time.time() >= relance:
            s.sendall(reponse)
            # L'espace ne part qu'une fois, « cd0 » toutes les 5 secondes.
            relance = fin if reponse == b" " else time.time() + 5
        try:
            morceau = s.recv(4096)
        except socket.timeout:
            continue
        journal.write(morceau); journal.flush()
        vu += morceau
        while etapes and etapes[0][0] in vu:
            vu = vu.split(etapes.pop(0)[0], 1)[1]
            relance = 0
if etapes:
    sys.exit("Bloqué avant : " + etapes[0][0].decode())
EOF
# Le CD contient des secrets : on le retire dans tous les cas (fichier effacé par « trap »).
qm set $ID --delete ide2 >/dev/null
[ $rc = 0 ] || { echo "Échec : lire /root/fw01-demarrage.log" >&2; exit 1; }
# Vérifie d'un coup le réseau, le certificat et la clé API. La clé passe par l'entrée standard, invisible dans « ps ».
printf 'user = "%s:%s"\n' "$CLE_API" "$(sed -n 's/^secret=//p' "$SECRETS/opnsense.key")" |
  curl -sf -K - --max-time 20 --retry 6 --retry-delay 5 --retry-all-errors --cacert "$SECRETS/opnsense-ca.pem" \
    -o /dev/null https://10.10.30.1/api/firewall/filter/searchRule
touch "$SECRETS/fw01.configure"
echo "fw01 est configuré et répond sur https://10.10.30.1"
