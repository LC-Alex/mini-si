terraform {
  required_version = ">= 1.8"
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.127.0"
    }
  }
}

# Le jeton vient de la variable d'environnement PROXMOX_VE_API_TOKEN.
provider "proxmox" {
  endpoint = var.adresse_proxmox
}
