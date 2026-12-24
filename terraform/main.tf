locals {
  vlan = { serveurs = 10, postes = 20, admin = 30 }

  conteneurs = {
    srv01   = { id = 111, vlan = "serveurs", ip = "10.10.10.20", ram = 512, disque = 6 }
    adm01   = { id = 130, vlan = "admin", ip = "10.10.30.10", ram = 1024, disque = 8 }
    wazuh01 = { id = 131, vlan = "admin", ip = "10.10.30.20", ram = 2048, disque = 14 }
  }

  windows = {
    dc01 = { id = 110, vlan = "serveurs", disque = 32 }
    pc01 = { id = 120, vlan = "postes", disque = 32 }
  }
}

resource "proxmox_virtual_environment_vm" "opnsense" {
  name            = "fw01"
  vm_id           = 100
  node_name       = var.noeud
  pool_id         = "mini-si"
  stop_on_destroy = true
  boot_order      = ["virtio0"]

  # L'agent invité n'est pas installé dans l'image OPNsense.
  agent {
    enabled = false
  }
  cpu {
    cores = 2
    type  = "host"
  }
  memory {
    dedicated = 2048
  }
  operating_system {
    type = "other"
  }
  serial_device {}

  disk {
    datastore_id = var.stockage
    import_from  = var.image_opnsense
    interface    = "virtio0"
    file_format  = "qcow2"
    size         = 16
  }

  # vtnet0 : Internet
  network_device {
    bridge = "vmbr0"
  }
  # vtnet1 : admin (LAN), vtnet2 : serveurs (OPT1), vtnet3 : postes (OPT2)
  dynamic "network_device" {
    for_each = [local.vlan.admin, local.vlan.serveurs, local.vlan.postes]
    content {
      bridge  = "vmbr1"
      vlan_id = network_device.value
    }
  }
}

resource "proxmox_virtual_environment_vm" "windows" {
  for_each = local.windows
  name     = each.key
  vm_id    = each.value.id
  # Version figée, comme Proxmox le fait pour Windows : le matériel ne change pas après une mise à jour.
  machine         = "pc-i440fx-11.1"
  node_name       = var.noeud
  pool_id         = "mini-si"
  on_boot         = false
  started         = false
  stop_on_destroy = true
  boot_order      = ["sata0"]

  agent {
    enabled = true
    # L'agent n'existe pas encore pendant l'installation : ne pas l'attendre.
    wait_for_ip {
      disabled = true
    }
  }
  cpu {
    cores = 2
    type  = "host"
  }
  memory {
    dedicated = 2048
  }
  operating_system {
    type = "win11"
  }

  # SATA et e1000e : Windows les reconnaît sans pilote supplémentaire.
  disk {
    datastore_id = var.stockage
    interface    = "sata0"
    size         = each.value.disque
    discard      = "on"
    file_format  = "qcow2"
  }
  network_device {
    bridge  = "vmbr1"
    model   = "e1000e"
    vlan_id = local.vlan[each.value.vlan]
  }

  lifecycle {
    # Démarrage à la main, une VM à la fois : le disque dur est lent.
    # installer-windows.sh branche puis retire les ISO : Terraform ne doit pas s'en mêler.
    ignore_changes = [started, cdrom, boot_order]
  }
}

resource "proxmox_virtual_environment_container" "linux" {
  for_each      = local.conteneurs
  vm_id         = each.value.id
  node_name     = var.noeud
  pool_id       = "mini-si"
  unprivileged  = true
  start_on_boot = false

  features {
    nesting = true
  }
  memory {
    dedicated = each.value.ram
    swap      = 512
  }
  disk {
    datastore_id = var.stockage
    size         = each.value.disque
  }
  network_interface {
    name    = "eth0"
    bridge  = "vmbr1"
    vlan_id = local.vlan[each.value.vlan]
  }
  initialization {
    hostname = each.key
    dns {
      servers = ["1.1.1.1"]
    }
    ip_config {
      ipv4 {
        address = "${each.value.ip}/24"
        gateway = replace(each.value.ip, "/[0-9]+$/", "1")
      }
    }
    user_account {
      keys = var.cles_ssh
    }
  }
  operating_system {
    template_file_id = var.modele_lxc
    type             = "ubuntu"
  }

  lifecycle {
    # Ajouter plus tard la clé d'adm01 ne doit pas détruire et recréer les conteneurs.
    ignore_changes = [initialization[0].user_account]
  }
}
