#!/usr/bin/env python3
"""Mesure le délai entre une action et l'alerte Wazuh correspondante.

Sur wazuh01 :
  chercher_alerte.py --depuis 2026-12-28T14:00:00+01:00 --agent dc01 --regle 60109
Code 0 si l'alerte existe, 1 sinon.
"""
import argparse
import json
import sys
from datetime import datetime


def lire_date(texte):
    date = datetime.fromisoformat(texte)
    if date.tzinfo is None:
        raise ValueError("la date doit avoir un fuseau, par exemple +01:00")
    return date


def chercher(lignes, depuis, agent, regle):
    """Renvoie (délai en secondes, alerte) pour la première alerte trouvée, sinon None."""
    for ligne in lignes:
        try:
            alerte = json.loads(ligne)
            date = lire_date(alerte["timestamp"])
            trouve = alerte["agent"]["name"].lower() == agent.lower() and alerte["rule"]["id"] == regle
        except (ValueError, KeyError, TypeError):
            continue  # ligne en cours d'écriture ou incomplète
        if trouve and date >= depuis:
            return (date - depuis).total_seconds(), alerte
    return None


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--depuis", required=True, type=lire_date)
    p.add_argument("--agent", required=True)
    p.add_argument("--regle", required=True)
    p.add_argument("--fichier", default="/var/ossec/logs/alerts/alerts.json")
    a = p.parse_args()
    with open(a.fichier, encoding="utf-8", errors="replace") as f:
        resultat = chercher(f, a.depuis, a.agent, a.regle)
    if resultat is None:
        print("Non détecté")
        return 1
    delai, alerte = resultat
    print(f"Détecté en {delai:.1f} s : {alerte['rule']['description']} (niveau {alerte['rule']['level']})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
