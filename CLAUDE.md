# mini-si

Un mini SI d'entreprise sur **Proxmox** : OPNsense et VLAN, Active Directory, poste Windows, Linux, Wazuh. Terraform crée, Ansible configure. On construit, on détecte, on restaure.
**But : un dépôt GitHub qu'Alex montre pour trouver un stage ou une alternance en infrastructure.** Il est en 2e année de Bachelor cybersécurité et IA : il doit pouvoir expliquer chaque ligne. Simple et compris vaut mieux que gros. Lui parler en français, simplement, en donnant le pourquoi.

## Travailler

- `PLAN.md` est la source de vérité. Avancer seul, phase par phase. Cocher une case seulement après avoir lu la vraie sortie de sa vérification.
- Corriger les fichiers du dépôt puis rejouer Ansible. Ne jamais réparer une VM à la main sans reporter la correction dans le code.
- Vérifier sur le web les versions et les commandes qui ont pu changer.
- Après trois échecs sur le même point, s'arrêter et expliquer ce qui bloque.
- Écrire dans `docs/journal.md` les pannes rencontrées et leur solution, en deux lignes chacune.

## Skills

| Besoin | Skill |
|---|---|
| Tout dérouler ou reprendre | `mini-si` |
| Installer Proxmox, créer les machines | `proxmox`, avec `vm-vmware` et les outils `vmws` |
| Pare-feu, domaine, Ansible | `configurer` |
| Alertes, pannes, mesures | `mesurer` |
| README, captures, GitHub | `publier` |

## Limites à ne pas dépasser

- **RAM : 12 Go pour Proxmox, tout compris.** Pas de LLM, rien sur la carte graphique. pc01 reste éteint quand il ne sert pas.
- **Disque : 90 Go au maximum, jamais sur C:.** Lancer `outils/garde-fou.ps1` avant ; s'il dit STOP, ne pas passer outre. Un disque dur convient : une seule installation à la fois, délais longs.
- Ne jamais toucher aux VM, dossiers ou dépôts des autres projets.
- Aucun mot de passe dans Git, dans le chat ou dans un journal.
- N'inventer aucun résultat. Une mesure ratée reste vide.
- Les alertes sont testées avec des actions d'administration normales, listées dans le skill `mesurer`. Pas d'outil d'attaque dans ce dépôt.
- Toujours montrer `terraform plan` avant `apply`. S'arrêter si une destruction n'était pas prévue.

## Demander à Alex, et seulement pour ça

- les fichiers à télécharger et les droits administrateur de Windows ;
- la saisie des mots de passe et la clé API d'OPNsense ;
- avant de désactiver une protection de Windows ;
- avant d'éteindre une VM qui n'est pas à ce projet ;
- avant toute suppression ou retour à un snapshot ;
- avant de rendre le dépôt public.
