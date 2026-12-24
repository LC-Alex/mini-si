import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent.parent / "outils"))
from chercher_alerte import chercher, lire_date  # noqa: E402


def alerte(heure, agent="DC01", regle="60109"):
    return json.dumps({"timestamp": f"2026-12-28T{heure}.000+0100", "agent": {"name": agent},
                       "rule": {"id": regle, "description": "x", "level": 8}})


class TestChercher(unittest.TestCase):
    depuis = lire_date("2026-12-28T14:00:00+01:00")

    def test_ignore_les_alertes_anterieures_et_donne_le_delai(self):
        self.assertEqual(chercher([alerte("13:59:00"), alerte("14:00:05")], self.depuis, "dc01", "60109")[0], 5)

    def test_ignore_les_autres_machines_et_regles(self):
        lignes = [alerte("14:00:05", agent="srv01"), alerte("14:00:05", regle="550")]
        self.assertIsNone(chercher(lignes, self.depuis, "dc01", "60109"))

    def test_supporte_une_ligne_coupee(self):
        self.assertIsNotNone(chercher(['{"timestamp": "20', alerte("14:00:01")], self.depuis, "dc01", "60109"))

    def test_refuse_une_date_sans_fuseau(self):
        with self.assertRaises(ValueError):
            lire_date("2026-12-28T14:00:00")


if __name__ == "__main__":
    unittest.main()
