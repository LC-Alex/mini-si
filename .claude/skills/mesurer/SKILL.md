---
name: mesurer
description: Vérifie que Wazuh voit des actions d'administration sensibles, provoque des pannes sur srv01 et mesure les délais. À utiliser pour la phase 4 ou pour refaire une mesure.
---

# Détecter et restaurer

## Alertes

Des actions d'administration ordinaires, avec un compte de test créé pour ça et supprimé après.

| Action | Agent | Règle |
|---|---|---|
| Un mot de passe faux à l'ouverture de session | pc01 | 60122 |
| Créer le compte `test.mesure` | dc01 | 60109 |
| Ajouter `test.mesure` au groupe Administrateurs, puis le retirer | dc01 | 60154 |
| Modifier un fichier dans `/srv/partage` | srv01 | 550 |

Le nom du groupe dépend de la langue : le trouver par son SID, `S-1-5-32-544`.

En root sur Proxmox, `outils/mesurer.sh` fait un essai et note sa ligne : `horloge`, `compte`, `groupe`, `fichier`, `erreur` ou `partage`. Depuis le PC, `outils/reconstruire-srv01.sh` détruit et recrée srv01, après accord d'Alex. pc01 doit être allumé. Rapatrier `docs/mesures.csv` avant de recopier le dépôt sur Proxmox.

À la main, pour chaque essai : noter l'heure avec son fuseau juste avant, agir, puis sur wazuh01 :

```bash
python3 chercher_alerte.py --depuis HEURE --agent dc01 --regle 60109
```

Vérifier avant que les horloges sont d'accord, sinon le délai est faux. Si une alerte manque, chercher où elle se perd : journal Windows, agent, serveur, règle. Puis expliquer la cause dans le journal.

## Pannes

Seule srv01 est concernée. Avant chaque essai : `verifier.yml` réussi, un fichier témoin daté dans `/srv/partage`, puis une sauvegarde.

| Panne | Remise en route |
|---|---|
| Vider `/srv/partage` | `mini-si-restaurer` depuis adm01 |
| `terraform apply -replace='proxmox_virtual_environment_container.linux["srv01"]'`, après accord d'Alex | clé SSH, `known_hosts`, `site.yml --limit srv01`, puis `mini-si-restaurer` |

Relire le plan de Terraform : seul srv01 doit être remplacé. Le délai s'arrête quand `verifier.yml` réussit. Comparer les fichiers avant et après avec `sha256sum`. Retirer l'ancien agent srv01 de Wazuh s'il apparaît en double.

## Noter

Trois essais par ligne dans `docs/mesures.csv`, y compris les ratés. Dans le README, donner la médiane et préciser le matériel.
