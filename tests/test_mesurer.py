"""Lance mesurer.sh avec de faux « pct » et « qm » : aucune machine n'est touchée."""
import csv
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

RACINE = Path(__file__).parent.parent
FAUX_PCT = """#!/usr/bin/env bash
echo "$*" >> appels
case "$*" in
  *chercher_alerte.py\\ --depuis*) echo "$REPONSE" ;;
  *hostname) echo "$NOM" ;;
  *"tee "*) cat > temoin ;;
  *"restic "*) if [ "$SAUVEGARDE" = bonne ]; then cat temoin; else echo ancienne; fi ;;
  *sha256sum*) if grep -q -e -delete appels; then echo "aaa  ./a"; else printf 'aaa  ./a\\nbbb  ./b\\n'; fi ;;
esac
"""
FAUX_QM = """#!/usr/bin/env bash
echo "$*" >> appels
code=0; case "$*" in *New-ADUser*) code=$CODE_CREATION ;; esac
echo "{\\"exitcode\\": $code, \\"out-data\\": \\"$(($(date +%s) + DECALAGE))\\"}"
"""

# Sous Windows, « python3 » n'existe pas toujours et ajoute des retours chariot.
FAUX_PYTHON = """#!/usr/bin/env bash
set -o pipefail
"$PYTHON" "$@" | tr -d '\\r'
"""


class TestMesurer(unittest.TestCase):
    def setUp(self):
        dossier = tempfile.TemporaryDirectory()
        self.addCleanup(dossier.cleanup)
        self.d = Path(dossier.name)
        (self.d / "outils").mkdir()
        (self.d / "docs").mkdir()
        shutil.copy(RACINE / "outils" / "mesurer.sh", self.d / "outils")
        entete = (RACINE / "docs" / "mesures.csv").read_text(encoding="utf-8").splitlines()[0]
        (self.d / "docs" / "mesures.csv").write_text(entete + "\n", encoding="utf-8", newline="\n")
        for nom, texte in (("pct", FAUX_PCT), ("qm", FAUX_QM), ("python3", FAUX_PYTHON)):
            (self.d / nom).write_text(texte, encoding="utf-8", newline="\n")
            (self.d / nom).chmod(0o755)

    def lancer(self, action, **reglages):
        env = {**os.environ, "ATTENTE": "0", "REPONSE": "Détecté en 2.5 s : x (niveau 8)", "NOM": "srv01",
               "SAUVEGARDE": "bonne", "CODE_CREATION": "0", "DECALAGE": "0", "PYTHON": sys.executable, **reglages}
        code = subprocess.run([shutil.which("bash"), "-c", 'PATH="$PWD:$PATH" bash outils/mesurer.sh ' + action],
                              cwd=self.d, env=env, capture_output=True).returncode
        with open(self.d / "docs" / "mesures.csv", encoding="utf-8", newline="") as f:
            lignes = list(csv.DictReader(f))
        return code, lignes, (self.d / "appels").read_text(encoding="utf-8")

    def test_note_le_delai_et_numerote_les_essais(self):
        self.lancer("fichier")
        code, lignes, _ = self.lancer("fichier")
        self.assertEqual(code, 0)
        self.assertEqual([(x["essai"], x["delai_s"]) for x in lignes], [("1", "2.5"), ("2", "2.5")])

    def test_alerte_absente_donne_un_delai_vide(self):
        _, lignes, _ = self.lancer("fichier", REPONSE="Non détecté")
        self.assertEqual((lignes[0]["delai_s"], lignes[0]["remarque"]), ("", "non détecté en 0 s"))

    def test_action_ratee_notee_et_compte_supprime(self):
        code, lignes, appels = self.lancer("compte", CODE_CREATION="1")
        self.assertEqual(code, 1)
        self.assertEqual((lignes[0]["delai_s"], lignes[0]["remarque"]), ("", "action en échec"))
        self.assertIn("Remove-ADUser", appels.splitlines()[-1])

    def test_groupe_mesure_ajout_et_retrait_puis_supprime_le_compte(self):
        code, lignes, appels = self.lancer("groupe")
        self.assertEqual(code, 0)
        self.assertEqual([x["evenement"] for x in lignes], ["groupe-ajout", "groupe-retrait"])
        self.assertIn("Remove-ADUser", appels.splitlines()[-1])

    def test_horloge_decalee_bloque_la_mesure(self):
        code, lignes, _ = self.lancer("compte", DECALAGE="60")
        self.assertEqual((code, lignes), (1, []))

    def test_erreur_ne_valide_qu_un_mot_de_passe_faux(self):
        code, lignes, appels = self.lancer("erreur", PAUSE="0")
        self.assertEqual((code, lignes[0]["evenement"]), (0, "mot-de-passe-faux"))
        avant_recherche = appels.split("--depuis")[0]
        self.assertEqual(avant_recherche.count("sendkey 120 ret"), 1)

    def test_partage_compte_les_fichiers_perdus(self):
        code, lignes, _ = self.lancer("partage")
        self.assertEqual(code, 0)
        self.assertEqual((lignes[0]["type"], lignes[0]["fichiers_perdus"]), ("panne", "1"))

    def test_partage_refuse_de_vider_sans_garde_fou(self):
        for reglage in ({"NOM": "adm01"}, {"SAUVEGARDE": "ancienne"}):
            with self.subTest(reglage):
                code, lignes, appels = self.lancer("partage", **reglage)
                self.assertEqual((code, lignes), (1, []))
                self.assertNotIn("-delete", appels)


if __name__ == "__main__":
    unittest.main()
