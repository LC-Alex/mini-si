# Fiche d'entretien

Dix questions qu'un recruteur peut poser. Les réponses sont des repères : à redire avec ses mots, après avoir ouvert le fichier indiqué.

État au 24/12/2026 : tout est installé et configuré. Trois alertes et une panne sur deux sont mesurées. Restent le mot de passe faux sur pc01 et la reconstruction de srv01. Relire cette fiche à la fin du projet.

## 1. Pourquoi des conteneurs et des VM ?

Un conteneur LXC utilise le noyau de Proxmox, donc il coûte peu de RAM. Je m'en sers pour les trois machines Linux. Windows et OPNsense, qui est basé sur FreeBSD, ont leur propre noyau : il leur faut une VM. En échange, un conteneur est moins bien isolé qu'une VM. Les miens sont « non privilégiés » : le root du conteneur n'est pas le root de Proxmox.

À vérifier : [terraform/main.tf](../terraform/main.tf) (`unprivileged = true`).

## 2. Comment le réseau est-il découpé, et pourquoi l'ordre des règles compte-t-il ?

Il y a trois VLAN : serveurs (10), postes (20) et administration (30). Pour passer de l'un à l'autre, il faut traverser OPNsense, qui applique la première règle qui correspond.

Pour les serveurs et les postes, l'ordre est :

1. autoriser les flux internes utiles, par exemple du poste vers l'Active Directory ;
2. bloquer et journaliser le reste vers les réseaux privés ;
3. autoriser DNS, HTTP, HTTPS et l'heure vers Internet.

Si l'étape 3 passait avant la 2, « HTTPS vers partout » ouvrirait aussi le HTTPS vers la zone admin. Autre piège : une règle posée sur plusieurs interfaces devient « flottante » et passe avant les autres. J'ai donc une règle par interface. La zone admin, elle, peut joindre tout le monde.

À vérifier : [ansible/parefeu.yml](../ansible/parefeu.yml) (`sequence` 100, 200, 300), [la liste des flux](../ansible/inventaire/group_vars/all/main.yml) et [la documentation d'OPNsense](https://docs.opnsense.org/manual/firewall.html).

## 3. Pourquoi Terraform et Ansible, et pas un seul des deux ?

Terraform crée les machines : RAM, disque, VLAN. Il garde un état et montre avec `plan` ce qu'il va changer. Ansible règle ce qu'il y a dedans : paquets, fichiers, services, et les règles d'OPNsense par son API. Tout n'est pas dans ces deux outils : la première configuration d'OPNsense est un script Bash, et Windows se configure en PowerShell.

À vérifier : [terraform/main.tf](../terraform/main.tf), [ansible/site.yml](../ansible/site.yml), [proxmox/configurer-fw.sh](../proxmox/configurer-fw.sh), [windows/](../windows/).

## 4. Pourquoi adm01 va-t-il chercher les sauvegardes ?

Si srv01 envoyait ses sauvegardes, il aurait un accès au dépôt. Un attaquant sur srv01 pourrait alors les effacer. Ici, c'est adm01 qui se connecte à srv01, et le pare-feu empêche srv01 de joindre la zone admin, sauf Wazuh. Le dépôt restic est chiffré et garde 7 sauvegardes quotidiennes et 4 hebdomadaires. Si la page d'accueil manque ou est vide, la sauvegarde est refusée.

La contrepartie : adm01 devient la machine la plus sensible, car il a une clé root sur les serveurs Linux.

À vérifier : [sauvegarder.sh.j2](../ansible/roles/sauvegarde/templates/sauvegarder.sh.j2) et [verifier.yml](../ansible/verifier.yml), qui teste que srv01 ne joint pas adm01 en SSH.

## 5. Quels droits a Terraform sur Proxmox ?

Il utilise un jeton du compte `terraform@pve`, pas le compte root. Ce compte a un rôle fait pour lui, `MiniSI`, posé seulement sur le groupe de machines `mini-si`, le stockage, le réseau du labo et le nœud. Il peut créer et supprimer les machines de ce groupe, mais il ne peut pas gérer les comptes ni les droits. Si le jeton fuit, les dégâts sont limités, pas nuls : il peut encore détruire le labo.

Le jeton est créé avec `--privsep 0` : il a les mêmes droits que le compte. C'est donc le compte qui est limité.

À vérifier : [proxmox/preparer-pve.sh](../proxmox/preparer-pve.sh) (`ROLE` et `pveum acl modify`).

## 6. Où sont les mots de passe et les clés ?

Pas dans Git. Des scripts en génèrent une partie au hasard et les rangent dans un dossier réservé à root sur Proxmox. Terraform lit son jeton dans une variable d'environnement. L'état de Terraform et `terraform.tfvars` sont ignorés par Git. OPNsense ne reçoit que l'empreinte du mot de passe root et du secret de l'API. Le compte API d'Ansible n'a que le droit sur les règles du pare-feu.

La limite : ces fichiers sont en clair sur Proxmox et adm01, protégés seulement par les droits. En entreprise, j'utiliserais un coffre de secrets.

À vérifier : [.gitignore](../.gitignore), [terraform/versions.tf](../terraform/versions.tf), [proxmox/configurer-fw.sh](../proxmox/configurer-fw.sh) (étapes 1 et 3).

## 7. Qu'est-ce que la virtualisation imbriquée, et quel problème a posé VBS ?

Proxmox est lui-même une VM dans VMware, et il lance d'autres VM. Il a donc besoin que VMware lui transmette la virtualisation du processeur. Au début, `/dev/kvm` n'existait pas : l'hyperviseur de Windows, dont se sert la protection VBS, gardait cette fonction pour lui.

La solution a été de ne plus lancer cet hyperviseur au démarrage, puis d'activer `vhv.enable` dans la VM. C'est un compromis : pendant le projet, Windows perd les protections basées sur VBS, et WSL 2 ne marche plus. Le réglage inverse est noté dans le journal. En entreprise, Proxmox serait installé directement sur un serveur.

À vérifier : [docs/journal.md](journal.md), et le test de `/dev/kvm` dans [proxmox/installer-pve.sh](../proxmox/installer-pve.sh).

## 8. Que veut dire idempotent, et comment le vérifier ?

On peut relancer le code : si tout est déjà en place, il ne change rien. Je lance donc deux fois. Le deuxième `terraform plan` n'annonce aucun changement. Pour Ansible, le deuxième passage donne `changed=0`. Ce test a servi : il a révélé que la sauvegarde changeait les droits d'un dossier privé.

Exemples dans le code : le dépôt restic n'est créé que s'il n'existe pas, et la page de l'intranet n'est jamais écrasée (`force: false`). Une exception voulue : `configurer-fw.sh` remet le disque du pare-feu à neuf, donc il refuse de repasser sur un pare-feu déjà configuré.

À vérifier : [PLAN.md](../PLAN.md), [le rôle sauvegarde](../ansible/roles/sauvegarde/tasks/main.yml), [le rôle web](../ansible/roles/web/tasks/main.yml).

## 9. Que détecte Wazuh ici, et que ne détecte-t-il pas ?

Quatre événements sont prévus : un mot de passe faux sur pc01 (règle 60122), un compte créé dans le domaine (60109), un changement dans le groupe Administrateurs (60154) et un fichier de l'intranet modifié (550). Ce sont des règles fournies par Wazuh. J'ai ajouté la surveillance en temps réel du dossier de l'intranet. Trois sont mesurés : 2,3 s pour le compte et le groupe, 0,7 s pour le fichier. Le mot de passe faux reste à tester.

Ce qui manque :

- la détection des vulnérabilités est coupée, car elle a besoin de l'indexer, que je n'installe pas ;
- les blocages du pare-feu restent dans OPNsense, ils ne sont pas envoyés à Wazuh ;
- Proxmox et OPNsense n'ont pas d'agent ;
- il n'y a ni tableau de bord ni notification : il faut lire le fichier d'alertes ;
- une action qui ne correspond à aucune règle ne donne pas d'alerte.

À vérifier : [le rôle wazuh_serveur](../ansible/roles/wazuh_serveur/tasks/main.yml), [agent.conf](../ansible/roles/wazuh_serveur/files/agent.conf), [chercher_alerte.py](../outils/chercher_alerte.py).

## 10. Quelles sont les limites du projet ?

- Tout est sur un seul PC et un seul disque. Si le disque meurt, les sauvegardes aussi. En vrai, il faudrait une copie ailleurs.
- Il n'y a qu'un contrôleur de domaine et qu'un pare-feu : si l'un tombe, rien ne le remplace.
- Seules les données de l'intranet sont sauvegardées, pas l'Active Directory.
- L'intranet est en HTTP.
- Le poste est un Windows Server avec bureau, pas un Windows 11.
- La virtualisation imbriquée ralentit tout : les délais mesurés ne vaudront que pour ce matériel.

À vérifier : [README.md](../README.md), [terraform/main.tf](../terraform/main.tf), [sauvegarder.sh.j2](../ansible/roles/sauvegarde/templates/sauvegarder.sh.j2).
