# mini-si

> **En construction.** Les résultats seront ajoutés quand ils auront été mesurés.

Un petit SI d'entreprise sur Proxmox, entièrement décrit en code : pare-feu et VLAN, Active Directory, poste Windows, serveur Linux et SIEM.

Le projet se déroule en trois temps : **je construis, je détecte, je restaure.** Terraform crée les machines, Ansible les configure, Wazuh les surveille. Puis je provoque des événements et des pannes, et je mesure ce qui se passe.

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

- **VLAN et blocage par défaut :** serveurs et postes ne se parlent que par les flux listés dans [ce fichier](ansible/inventaire/group_vars/all/main.yml).
- **LXC pour Linux, VM pour le reste :** un conteneur partage le noyau de Proxmox, donc il coûte peu de RAM. Windows et OPNsense ont leur propre noyau, il leur faut une VM.
- **Terraform avec un compte limité :** il a un rôle dédié et non les droits administrateur.
- **Wazuh sans tableau de bord :** le serveur seul détecte et écrit les alertes. J'économise plusieurs Go de RAM, mais je perds l'interface.
- **adm01 va chercher les sauvegardes :** si srv01 est compromis, il ne peut pas les effacer.

## Résultats

À remplir avec de vraies mesures.

| Événement provoqué | Alerte attendue | Détecté en |
|---|---|---|
| Mot de passe faux sur pc01 | 60122 | |
| Compte créé dans le domaine | 60109 | |
| Compte ajouté au groupe Administrateurs | 60154 | |
| Fichier de l'intranet modifié | 550 | |

| Panne | Remise en route en | Données perdues |
|---|---|---|
| Données de l'intranet effacées | | |
| srv01 détruit puis recréé par Terraform | | |

## Lancer le projet

Proxmox VE 9 tourne ici dans une VM VMware Workstation, installé par-dessus Debian 13 avec [ce script](proxmox/installer-pve.sh). Il faut aussi l'ISO d'évaluation de Windows Server 2022, celle de virtio-win et l'image « nano » d'OPNsense. L'ordre exact est dans [PLAN.md](PLAN.md).

```bash
terraform -chdir=terraform apply       # depuis le PC
ansible-playbook parefeu.yml site.yml  # depuis adm01, dossier ansible
ansible-playbook verifier.yml
```

## Limites

- Proxmox tourne dans une autre VM : c'est plus lent qu'en vrai.
- Tout est sur une seule machine : si son disque meurt, les sauvegardes aussi.
- Il n'y a qu'un contrôleur de domaine.
- L'assignation des cartes d'OPNsense se fait à la main au premier démarrage.
- L'intranet est en HTTP, sur un réseau de labo fermé.

## Qui a fait quoi

À remplir : ce que j'ai choisi, vérifié et mesuré, et ce que Claude Code a écrit.
