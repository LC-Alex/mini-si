---
name: mini-si
description: Déroule ou reprend tout le projet mini-si sur Proxmox en autonomie, de l'installation au dépôt GitHub. À utiliser quand Alex dit « lance le projet », « continue » ou « fais tout ».
---

# Dérouler le projet

1. Lire `CLAUDE.md` et `PLAN.md`. Reprendre à la première case non cochée.
2. Vérifier l'état réel (`terraform plan`, `qm list`, `pct list`) : une case cochée peut ne plus être vraie.
3. En phase 0, demander à Alex **en une seule fois** tout ce que lui seul peut fournir.
4. Suivre le skill de la phase : `proxmox` (0 à 2), `configurer` (3), `mesurer` (4), `publier` (5).
5. À la fin de chaque phase : lancer ses vérifications, cocher, faire un commit local, dire en deux phrases ce qui marche et ce qu'il faut retenir.
