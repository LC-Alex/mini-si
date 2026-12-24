---
name: publier
description: Prépare le README, les captures, la fiche d'entretien et le dépôt GitHub de mini-si. À utiliser pour la phase 5.
---

# Publier

1. Remplir le README avec les vraies mesures. Style sobre : pas d'emojis, pas de superlatifs, phrases courtes. Retirer « En construction » seulement si tout le plan est coché.
2. Captures utiles : schéma réseau de Proxmox, règles OPNsense, `verifier.yml` réussi, alerte Wazuh. Relire chaque image.
3. Écrire `docs/entretien.md` : dix questions qu'un recruteur peut poser, avec des réponses courtes tirées du projet. Exemples : pourquoi adm01 va chercher les sauvegardes ? pourquoi des conteneurs et des VM ?
4. Poser ces questions à Alex et compléter « Qui a fait quoi » avec lui, sans écrire à sa place.
5. Chercher des secrets dans **tout l'historique** avec `gitleaks`. Vérifier aussi l'adresse mail des commits.
6. Créer le dépôt en **privé** : `gh repo create mini-si --private --source=. --push`. Attendre que le contrôle soit vert.
7. Demander l'accord d'Alex, puis rendre le dépôt public. Proposer de l'ajouter à son README de profil.
