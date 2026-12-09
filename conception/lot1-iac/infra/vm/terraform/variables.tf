variable "libvirt_uri" {
  description = "Hyperviseur KVM piloté par SSH"
  type        = string
  default     = "qemu+ssh://ops@kvm-01.lab.example/system"
}

variable "cloud_image_url" {
  description = "Image cloud de base (Debian 12 generic)"
  type        = string
  default     = "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2"
}

variable "ssh_public_key" {
  description = "Clé publique déposée par cloud-init (fournie à l'exécution, jamais versionnée)"
  type        = string
}

variable "vms" {
  description = "VM du lab : rôle Ansible, ressources et réseau"
  type = map(object({
    memory  = number
    vcpu    = number
    disk_gb = number
    network = string
    groupe  = string
  }))
  default = {
    siem-01   = { memory = 8192, vcpu = 4, disk_gb = 60, network = "gestion", groupe = "siem" }
    sensor-01 = { memory = 2048, vcpu = 2, disk_gb = 20, network = "lab", groupe = "sensors" }
    target-01 = { memory = 1024, vcpu = 1, disk_gb = 15, network = "lab", groupe = "targets" }
  }
}
