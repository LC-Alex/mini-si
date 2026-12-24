# mini-si

> **En construction.** Le labo est installé et mesuré. Il reste à relire le projet.

Un petit SI d'entreprise sur Proxmox, décrit en code : pare-feu et VLAN, Active Directory, poste Windows, serveur Linux et SIEM.

Le projet se déroule en trois temps : **je construis, je détecte, je restaure.** Terraform crée les machines, Ansible configure le pare-feu et Linux, PowerShell configure Windows, Wazuh surveille. Puis je provoque des événements et des pannes, et je mesure ce qui se passe.

## Architecture

```mermaid
flowchart TB
    I((Internet)) --- F[fw01<br/>OPNsense]
    F --- V10[VLAN 10 serveurs<br/>10.10.10.0/24]
    F --- V20[VLAN 20 postes<br/>10.10.20.0/24]
    F --- V30[VLAN 30 admin<br/>10.10.30.0/24]
    V10 --- D[dc01<br/>Active Directory, DNS]
    V10 --- S[srv01<br/>intranet]
    V20 --- P[pc01<br/>poste du domaine]
    V30 --- A[adm01<br/>Ansible, sauvegardes]
    V30 --- W[wazuh01<br/>SIEM]
```

| Machine | Type | Système | RAM |
|---|---|---|---|
| fw01 | VM | OPNsense | 2 Go |
| dc01 | VM | Windows Server 2022 Core | 2 Go |
| pc01 | VM | Windows Server 2022 avec bureau, utilisé comme poste | 2 Go |
| srv01 | conteneur LXC | Ubuntu 24.04 | 512 Mo |
| adm01 | conteneur LXC | Ubuntu 24.04 | 1 Go |
| wazuh01 | conteneur LXC | Ubuntu 24.04 | 2 Go |

Total : 9,5 Go, dans un Proxmox à 12 Go.

## Mes choix

- **VLAN et blocage par défaut :** serveurs et postes n'ont droit qu'aux flux listés dans [ce fichier](ansible/inventaire/group_vars/all/main.yml). La zone admin peut joindre les autres.
- **LXC pour Linux, VM pour le reste :** un conteneur partage le noyau de Proxmox, donc il coûte peu de RAM. Windows et OPNsense ont leur propre noyau, il leur faut une VM.
- **Terraform avec un compte limité :** il a un rôle dédié et non les droits administrateur.
- **Wazuh sans tableau de bord :** le serveur seul détecte et écrit les alertes. J'économise plusieurs Go de RAM, mais je perds l'interface.
- **OPNsense configuré sans rien taper :** [un script](proxmox/configurer-fw.sh) lui donne ses cartes, ses adresses, son certificat et une clé API limitée aux règles du pare-feu. Ansible pose ensuite les règles.
- **adm01 va chercher les sauvegardes :** si srv01 est compromis, il ne peut pas les effacer.

## Résultats

Médianes de deux à quatre essais valides, faits le 24/12/2026 sur un i7-9700K avec un disque dur. Tous les essais, ratés compris, sont dans [mesures.csv](docs/mesures.csv), et de vraies sorties dans [preuves.md](docs/preuves.md).

| Événement provoqué | Alerte attendue | Détecté en |
|---|---|---|
| Mot de passe faux sur pc01 | 60122 | 1,9 s |
| Compte créé dans le domaine | 60109 | 2,3 s |
| Compte ajouté au groupe Administrateurs | 60154 | 2,3 s |
| Fichier de l'intranet modifié | 550 | 0,7 s |

| Panne | Remise en route en | Données perdues |
|---|---|---|
| Données de l'intranet effacées | 10 s | aucune |
| srv01 détruit puis recréé par Terraform | 1 min 47 s | aucune |

À lire avec prudence :

- Sur dc01, le délai comprend le lancement de PowerShell, environ 2 secondes. La détection elle-même est plus rapide.
- La restauration porte sur trois petits fichiers, sauvegardés juste avant. Un vrai serveur de fichiers prendrait plus de temps, et perdrait ce qui a changé depuis la dernière nuit.
- srv01 a été recréé trois fois : un échec, puis 100 s et 114 s. L'échec venait du pare-feu, qui gardait l'ancienne carte réseau en mémoire.
- Les actions sont lancées par des scripts, y compris le mot de passe faux, tapé au clavier virtuel de pc01.
- Trois essais d'alertes sont écartés : deux avec une horloge instable, un où dc01 n'a pas répondu à temps à Proxmox.

## Lancer le projet

Proxmox VE 9 tourne ici dans une VM VMware Workstation, installé par-dessus Debian 13 avec [ce script](proxmox/installer-pve.sh). Il faut aussi l'ISO d'évaluation de Windows Server 2022, celle de virtio-win et l'image « nano » d'OPNsense. Le suivi est dans [PLAN.md](PLAN.md).

L'ordre :

1. Sur Proxmox, `proxmox/preparer-pve.sh` prépare le réseau, le modèle Ubuntu et le compte de Terraform. L'image d'OPNsense est convertie en qcow2.
2. Depuis le PC, Terraform crée les machines.
3. Sur Proxmox, `proxmox/configurer-fw.sh` configure OPNsense, puis `proxmox/installer-windows.sh` installe dc01 et pc01.
4. Sur adm01, on installe Ansible et on copie la clé API et le certificat d'OPNsense. Ansible pose alors les règles du pare-feu.
5. Les [scripts PowerShell](windows/) créent le domaine et y ajoutent pc01.
6. Ansible configure Linux et le serveur Wazuh. L'agent Wazuh est ensuite installé sur les deux Windows.
7. `verifier.yml` contrôle l'ensemble.

```bash
# Depuis le PC
terraform -chdir=terraform plan
terraform -chdir=terraform apply

# Sur Proxmox, en root
bash proxmox/configurer-fw.sh CLE_SSH.pub
bash proxmox/installer-windows.sh installer dc01   # puis : finir dc01, et pareil pour pc01

# Sur adm01, dossier ansible
ansible-playbook parefeu.yml    # avant le domaine
ansible-playbook site.yml       # après le domaine
ansible-playbook verifier.yml   # après l'agent Wazuh sur Windows
```

## Limites

- Proxmox tourne dans une autre VM : c'est plus lent qu'en vrai.
- Tout est sur une seule machine : si son disque meurt, les sauvegardes aussi.
- Le mot de passe des sauvegardes n'est que sur adm01, avec elles : si adm01 est perdu, elles sont illisibles.
- Il n'y a qu'un contrôleur de domaine.
- L'API de Wazuh garde ses mots de passe d'usine : elle n'écoute donc que sur wazuh01 lui-même.
- Windows n'a pas reçu ses mises à jour, et OPNsense tourne avec 2 Go de RAM alors que 3 sont conseillés.
- La préparation d'adm01 et le lancement des scripts Windows se font encore à la main.
- L'intranet est en HTTP, sur un réseau de labo fermé.

## Qui a fait quoi

J'ai fait ce projet avec Claude Code, une IA qui écrit et exécute du code. Nous avons travaillé ensemble : je fixe le but et les limites, il réalise, je tranche.

- **Moi :** j'ai voulu ce projet et fixé son but. J'ai préparé l'outil qui permet à Claude Code de piloter VMware : il a servi à créer et préparer la VM Proxmox sans toucher à la fenêtre de VMware. Cet outil part de [vmws-mcp](https://github.com/Fabien-Aly/vmws-mcp) de Fabien-Aly, et j'y ai ajouté entre autres la création d'autres systèmes, le contrôle de la RAM et un installateur. J'ai aussi choisi de faire tourner Proxmox dans VMware sur mon PC, accepté de couper l'hyperviseur de Windows, et donné mon accord avant chaque destruction de données ou de machine.
- **Claude Code :** il a écrit la plus grande partie du code et de la documentation de ce dépôt, installé les machines, cherché les pannes et lancé les mesures.
