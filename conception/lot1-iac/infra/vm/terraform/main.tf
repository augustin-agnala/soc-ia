# Profil VM du lot 1 : squelette de conception tiré du cahier des charges, non appliqué.
terraform {
  required_version = ">= 1.6"
  required_providers {
    libvirt = { source = "dmacvicar/libvirt", version = "~> 0.7" }
  }
}

provider "libvirt" {
  uri = var.libvirt_uri
}

# Réseau de gestion (NAT) : Ansible et le SIEM joignent les VM.
resource "libvirt_network" "gestion" {
  name      = "soc-gestion"
  mode      = "nat"
  addresses = ["10.20.0.0/24"]
  dhcp { enabled = true }
}

# Réseau du lab d'attaque : isolé, sans route sortante.
resource "libvirt_network" "lab" {
  name      = "soc-lab"
  mode      = "none"
  addresses = ["10.30.0.0/24"]
  dhcp { enabled = true }
}

resource "libvirt_volume" "base" {
  name   = "debian12-base.qcow2"
  source = var.cloud_image_url
  pool   = "default"
}

resource "libvirt_volume" "disk" {
  for_each       = var.vms
  name           = "${each.key}.qcow2"
  base_volume_id = libvirt_volume.base.id
  pool           = "default"
  size           = each.value.disk_gb * 1024 * 1024 * 1024
}

resource "libvirt_cloudinit_disk" "init" {
  for_each = var.vms
  name     = "${each.key}-init.iso"
  pool     = "default"
  user_data = templatefile("${path.module}/cloud-init/user-data.yaml", {
    hostname       = each.key
    ssh_public_key = var.ssh_public_key
  })
}

locals {
  reseaux = {
    gestion = libvirt_network.gestion.id
    lab     = libvirt_network.lab.id
  }
}

resource "libvirt_domain" "vm" {
  for_each  = var.vms
  name      = "soc-${each.key}"
  memory    = each.value.memory
  vcpu      = each.value.vcpu
  cloudinit = libvirt_cloudinit_disk.init[each.key].id

  network_interface {
    network_id     = local.reseaux[each.value.network]
    wait_for_lease = true
  }

  disk {
    volume_id = libvirt_volume.disk[each.key].id
  }

  console {
    type        = "pty"
    target_type = "serial"
    target_port = "0"
  }
}
