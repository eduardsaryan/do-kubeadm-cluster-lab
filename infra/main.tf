locals {
  cluster_tag       = "${var.project_name}-node"
  control_plane_tag = "${var.project_name}-control-plane"
  worker_tag        = "${var.project_name}-worker"
  ssh_keys          = var.create_ssh_key ? [digitalocean_ssh_key.admin[0].fingerprint] : var.ssh_key_fingerprints
  worker_names      = [for index in range(var.worker_count) : format("%s-worker-%02d", var.project_name, index + 1)]
}

resource "digitalocean_ssh_key" "admin" {
  count      = var.create_ssh_key ? 1 : 0
  name       = "${var.project_name}-admin"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "digitalocean_vpc" "cluster" {
  name     = "${var.project_name}-vpc"
  region   = var.region
  ip_range = var.vpc_cidr
}

resource "digitalocean_tag" "cluster" {
  name = local.cluster_tag
}

resource "digitalocean_tag" "control_plane" {
  name = local.control_plane_tag
}

resource "digitalocean_tag" "worker" {
  name = local.worker_tag
}

resource "digitalocean_droplet" "control_plane" {
  image             = var.droplet_image
  name              = "${var.project_name}-cp-01"
  region            = var.region
  size              = var.control_plane_size
  ssh_keys          = local.ssh_keys
  vpc_uuid          = digitalocean_vpc.cluster.id
  monitoring        = true
  graceful_shutdown = true
  tags              = [digitalocean_tag.cluster.name, digitalocean_tag.control_plane.name]
}

resource "digitalocean_droplet" "worker" {
  for_each = toset(local.worker_names)

  image             = var.droplet_image
  name              = each.value
  region            = var.region
  size              = var.worker_size
  ssh_keys          = local.ssh_keys
  vpc_uuid          = digitalocean_vpc.cluster.id
  monitoring        = true
  graceful_shutdown = true
  tags              = [digitalocean_tag.cluster.name, digitalocean_tag.worker.name]
}

resource "digitalocean_loadbalancer" "app" {
  name        = "${var.project_name}-app-lb"
  region      = var.region
  droplet_tag = digitalocean_tag.cluster.name
  size        = "lb-small"

  forwarding_rule {
    entry_protocol  = "http"
    entry_port      = 80
    target_protocol = "http"
    target_port     = 30080
  }

  forwarding_rule {
    entry_protocol  = "tcp"
    entry_port      = 443
    target_protocol = "tcp"
    target_port     = 30443
  }

  healthcheck {
    protocol = "tcp"
    port     = 30080
  }
}

resource "digitalocean_firewall" "cluster" {
  name = "${var.project_name}-firewall"
  tags = [digitalocean_tag.cluster.name]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.admin_cidrs
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "6443"
    source_addresses = var.admin_cidrs
  }

  inbound_rule {
    protocol    = "tcp"
    port_range  = "6443"
    source_tags = [digitalocean_tag.cluster.name]
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "1-65535"
    source_addresses = [var.vpc_cidr]
  }

  inbound_rule {
    protocol         = "udp"
    port_range       = "1-65535"
    source_addresses = [var.vpc_cidr]
  }

  inbound_rule {
    protocol         = "icmp"
    source_addresses = [var.vpc_cidr]
  }

  inbound_rule {
    protocol                  = "tcp"
    port_range                = "30080"
    source_load_balancer_uids = [digitalocean_loadbalancer.app.id]
  }

  inbound_rule {
    protocol                  = "tcp"
    port_range                = "30443"
    source_load_balancer_uids = [digitalocean_loadbalancer.app.id]
  }

  outbound_rule {
    protocol              = "tcp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "udp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "icmp"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
}
