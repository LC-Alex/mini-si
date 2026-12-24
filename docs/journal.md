# Journal

Défauts trouvés à la relecture, avant tout déploiement :

- **Pare-feu, ordre des règles.** Une règle posée sur deux interfaces devient « flottante » et passe avant les autres : les blocages auraient coupé AD et Wazuh.
  Solution : une règle par interface dans `parefeu.yml`.
- **Pare-feu, règles non appliquées.** La collection enregistre les règles sans recharger le pare-feu.
  Solution : `reload: true` dans `parefeu.yml`.
- **Intranet après restauration.** Les fichiers restaurés perdaient le groupe `www-data`, nginx n'aurait pas pu les lire.
  Solution : dossier en `2750` (setgid).
- **Clé SSH d'adm01.** L'ajouter dans Terraform aurait détruit et recréé les conteneurs.
  Solution : `ignore_changes` sur le compte.
- **Dossier des VM.** `vm_create` range les VM sur F:, presque plein.
  Solution : `new_debian_vm.py --dir E:/VM/mini-si`.

Pendant l'installation de Proxmox (24/12/2026) :

- **Virtualisation bloquée.** Dans la VM `pve`, `grep -c vmx /proc/cpuinfo` donne 0 et `/dev/kvm` n'existe pas : l'hyperviseur de Windows, démarré depuis l'installation de WSL 2, garde la virtualisation pour lui.
  Solution : `bcdedit /set hypervisorlaunchtype off` avec l'accord d'Alex, redémarrage, puis `vhv.enable = "TRUE"` dans le `.vmx`. Retour en arrière : `auto`.
- **DNS vide après le passage en adresse fixe.** Plus aucun client DHCP ne remplit `/etc/resolv.conf`.
  Solution : `installer-pve.sh` ajoute la passerelle NAT comme DNS si aucun n'est présent.

Pendant la création des machines (24/12/2026) :

- **Le deuxième `terraform plan` voulait modifier les VM Windows.** Proxmox fige lui-même la version de carte mère de ces VM.
  Solution : l'écrire dans `main.tf` avec `machine`.
- **OPNsense demandait des réponses à la console.** Au premier démarrage, il sait importer un `config.xml` depuis un CD.
  Solution : `proxmox/configurer-fw.sh` fabrique ce CD et répond par le port série.
- **Clé API refusée (401).** OPNsense 26.7 veut exactement `clé|empreinte` ; les versions suivantes acceptent des champs en plus.
  Solution : n'écrire que ces deux champs, et tester l'API à la fin du script.

Pendant la configuration (24/12/2026) :

- **`parefeu.yml` échouait sur chaque règle.** La collection parle à OPNsense en HTTP/2 et il lui manquait un paquet Python.
  Solution : `parefeu.yml` installe lui-même `python3-httpx` et `python3-h2`.
- **Ansible refusait de démarrer dans adm01** (`unsupported locale setting`). `pct exec` transmet la langue de Proxmox, absente du conteneur.
  Solution : lancer avec `pct exec 130 -- env LC_ALL=C.UTF-8 ...`.
- **`site.yml` changeait toujours une chose après une sauvegarde.** `rsync -a` donnait à la copie privée d'adm01 les droits du dossier de srv01.
  Solution : `rsync -rlt`, qui ne recopie pas les droits. La restauration pose déjà les siens.
- **Fin d'installation de Windows annoncée trop tôt.** L'agent invité répond avant que le premier script ait effacé le mot de passe.
  Solution : ce script crée `C:\mini-si\pret` en dernier, et `installer-windows.sh` attend ce fichier.
- **Impossible de mettre à jour un script dans dc01.** Les fichiers copiés depuis un CD restent en lecture seule.
  Solution : `00-premier-demarrage.ps1` enlève cet attribut.

Pendant les mesures (24/12/2026) :

- **L'horloge de Proxmox sautait de plusieurs secondes.** VMware et `chrony` la réglaient en même temps. Les deux premiers essais sont écartés.
  Solution : `installer-pve.sh` coupe la synchronisation de VMware et garde `chrony`.
- **dc01 avait 10 secondes d'avance.** Il ne lisait l'heure nulle part, alors que tout le domaine la prend chez lui.
  Solution : `02-objets.ps1` le règle sur un serveur de temps d'Internet.
- **Un essai sur dc01 a échoué sans réponse** (`guest-exec-status failed - got timeout`). Proxmox attend 5 secondes et Windows, chargé, n'a pas répondu à temps.
  Solution : l'essai est noté comme raté et un autre est fait. Non reproduit en 14 commandes.
- **srv01 recréé, mais injoignable.** Le pare-feu garde 20 minutes l'ancienne carte réseau de srv01 en mémoire (table ARP).
  Solution : un `ping` depuis le nouveau srv01 lui montre la nouvelle carte. `reconstruire-srv01.sh` le fait.

Pendant l'audit avant de montrer le projet (24/12/2026) :

- **L'API de Wazuh était ouverte à toute la zone admin**, avec ses mots de passe d'usine. Le pare-feu la bloquait déjà pour les serveurs et les postes.
  Solution : elle n'écoute plus que sur `127.0.0.1`, et `verifier.yml` le contrôle.
