---
name: configurer
description: Configure le pare-feu OPNsense, le domaine Active Directory, le poste, les serveurs Linux et Wazuh de mini-si. À utiliser pour la phase 3 ou après avoir modifié le code Ansible ou PowerShell.
---

# Configurer

## 1. adm01

Ansible tourne dans adm01 : pas besoin de WSL sur le PC.

1. Copier le dépôt dans `/root/mini-si` d'adm01 (`git archive`, puis `pct push 130`).
2. `apt-get install -y ansible-core git python3-httpx`, puis `ansible-galaxy collection install -r requirements.yml` dans `ansible/`.
3. Créer la clé SSH de root sur adm01. L'ajouter à `cles_ssh` dans `terraform.tfvars` **et** aux `authorized_keys` de srv01 et wazuh01 avec `pct exec`. Vérifier avec `terraform plan` que ce changement ne recrée rien ; sinon, ajouter `initialization[0].user_account` à `ignore_changes`.
4. Remplir `known_hosts` en lisant les empreintes par `pct exec`, pas par le réseau : c'est ce qui garantit qu'on parle à la bonne machine.

## 2. Pare-feu

Mettre la clé API dans `/root/.mini-si/opnsense.key` et le certificat d'OPNsense dans `/root/.mini-si/opnsense-ca.pem` (droits 600). Le certificat doit être valable pour `10.10.30.1` : en créer un depuis l'autorité interne d'OPNsense si besoin.

Snapshot de fw01, puis `ansible-playbook parefeu.yml` deux fois. La version de la collection doit correspondre à celle d'OPNsense.

## 3. Domaine et poste

Les scripts sont déjà dans `C:\mini-si`. Les lancer depuis Proxmox avec `qm guest exec`, et lire le code de retour. Passer les mots de passe par l'entrée standard (`--pass-stdin`), jamais en argument : les arguments sont visibles dans la liste des processus.

| Machine | Ordre |
|---|---|
| dc01 (110) | `03-reseau.ps1`, snapshot, `01-domaine.ps1`, redémarrage, redirecteur DNS vers 1.1.1.1, `02-objets.ps1` deux fois, `05-wazuh.ps1` |
| pc01 (120) | `03-reseau.ps1`, `04-joindre.ps1`, redémarrage, `05-wazuh.ps1` |

Les paramètres sont en tête de chaque script. Installer Wazuh sur Windows **après** `site.yml`, car le serveur doit exister. Les mises à jour de Windows se font avant le snapshot.

## 4. Linux et Wazuh

1. Vérifier que `wazuh_version` existe toujours et reste en 4.14 : la version 5 change l'architecture, ce projet n'est pas prévu pour elle.
2. `ansible-playbook site.yml` deux fois, puis `verifier.yml`.
3. `mini-si-sauvegarder`, puis `systemctl list-timers mini-si-sauvegarde.timer`.

Si `systemd` se plaint dans un conteneur, lire le journal et corriger le rôle. Ne pas passer le conteneur en mode privilégié.
