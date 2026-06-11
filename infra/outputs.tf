output "control_plane_public_ip" {
  value = digitalocean_droplet.control_plane.ipv4_address
}

output "control_plane_private_ip" {
  value = digitalocean_droplet.control_plane.ipv4_address_private
}

output "worker_public_ips" {
  value = {
    for name, droplet in digitalocean_droplet.worker : name => droplet.ipv4_address
  }
}

output "worker_private_ips" {
  value = {
    for name, droplet in digitalocean_droplet.worker : name => droplet.ipv4_address_private
  }
}

output "app_load_balancer_ip" {
  value = digitalocean_loadbalancer.app.ip
}

output "ansible_inventory" {
  value = templatefile("${path.module}/templates/inventory.ini.tftpl", {
    control_plane_name       = digitalocean_droplet.control_plane.name
    control_plane_public_ip  = digitalocean_droplet.control_plane.ipv4_address
    control_plane_private_ip = digitalocean_droplet.control_plane.ipv4_address_private
    workers = [
      for name, droplet in digitalocean_droplet.worker : {
        name       = droplet.name
        public_ip  = droplet.ipv4_address
        private_ip = droplet.ipv4_address_private
      }
    ]
    ssh_private_key_path      = var.ssh_private_key_path
    control_plane_endpoint    = digitalocean_droplet.control_plane.ipv4_address
    pod_cidr                  = var.pod_cidr
    service_cidr              = var.service_cidr
    kubernetes_minor_version  = var.kubernetes_minor_version
    app_load_balancer_ip      = digitalocean_loadbalancer.app.ip
  })
  sensitive = true
}
