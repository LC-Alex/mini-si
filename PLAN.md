# Plan

## Phase 0 : préparer
- [x] Choix d'Alex : Proxmox dans VMware, sur ce PC
- [x] Les outils `vmws` répondent : `vm_list` renvoie une liste
- [x] État de VBS lu : elle bloque. Alex accepte de couper l'hyperviseur Windows pendant le projet (24/12/2026)
- [x] `outils/garde-fou.ps1 -RamMo 12288 -DisqueGo 90` affiche FEU VERT
- [ ] ISO Windows Server 2022, virtio-win, Debian 13 netinst et image nano d'OPNsense présentes, empreintes vérifiées (reste : virtio-win et Windows Server, sans empreinte officielle trouvée)
- [x] Terraform installé, dépôt Git local créé

## Phase 1 : Proxmox
- [x] Proxmox VE installé, `pveversion` répond en SSH
- [ ] `/dev/kvm` existe dans la VM `pve`
- [x] `preparer-pve.sh` lancé deux fois sans erreur

## Phase 2 : machines
- [ ] `terraform plan` relu, puis `apply` réussi
- [ ] Deuxième `terraform plan` : aucun changement
- [ ] OPNsense : cartes assignées, adresses posées, Internet joignable depuis adm01
- [ ] dc01 installé, puis pc01
- [ ] Un snapshot `propre` de fw01, dc01 et pc01 (les conteneurs se recréent avec Terraform)

## Phase 3 : configuration
- [ ] `parefeu.yml` passé deux fois, la deuxième avec `changed=0`
- [ ] Domaine créé, `02-objets.ps1` lancé deux fois, 4 utilisateurs les deux fois
- [ ] pc01 dans le domaine
- [ ] `site.yml` passé deux fois, la deuxième avec `changed=0`
- [ ] `verifier.yml` sans échec, première sauvegarde réussie

## Phase 4 : mesurer
- [ ] Quatre alertes mesurées, trois essais chacune
- [ ] Deux pannes mesurées, trois essais chacune

## Phase 5 : publier
- [ ] README complété avec les mesures et les limites constatées
- [ ] Captures relues : aucun mot de passe ni élément personnel
- [ ] Contrôle GitHub Actions vert sur le dépôt privé
- [ ] Fiche `docs/entretien.md` relue avec Alex
- [ ] Accord d'Alex, puis dépôt public
