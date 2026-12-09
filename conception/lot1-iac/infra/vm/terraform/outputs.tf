# Inventaire Ansible produit par Terraform : les adresses des VM créées alimentent vm.ini.
output "inventaire_ansible" {
  value = join("\n", flatten([
    for groupe in distinct([for v in var.vms : v.groupe]) : concat(
      ["[${groupe}]"],
      [for nom, v in var.vms : "${nom} ansible_host=${libvirt_domain.vm[nom].network_interface[0].addresses[0]}" if v.groupe == groupe],
      [""]
    )
  ]))
}
