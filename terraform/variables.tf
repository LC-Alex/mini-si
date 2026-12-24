variable "adresse_proxmox" {
  description = "Adresse de Proxmox, par exemple https://192.168.80.10:8006/"
  type        = string
}
variable "noeud" {
  description = "Nom du nœud Proxmox"
  type        = string
  default     = "pve"
}
variable "stockage" {
  description = "Stockage des disques"
  type        = string
  default     = "local"
}
variable "modele_lxc" {
  description = "Modèle affiché par preparer-pve.sh"
  type        = string
}
variable "image_opnsense" {
  description = "Image OPNsense nano, convertie en qcow2"
  type        = string
  default     = "local:import/opnsense.qcow2"
}
variable "cles_ssh" {
  description = "Clés SSH publiques : le PC, puis adm01"
  type        = list(string)
}
