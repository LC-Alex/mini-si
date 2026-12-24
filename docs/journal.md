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
