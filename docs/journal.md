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
