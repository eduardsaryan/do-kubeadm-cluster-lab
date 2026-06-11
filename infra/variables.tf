variable "project_name" {
  description = "Name prefix for the lab resources"
  type        = string
  default     = "do-kubeadm-lab"
}

variable "region" {
  description = "DigitalOcean region slug"
  type        = string
  default     = "fra1"
}

variable "vpc_cidr" {
  description = "Private VPC CIDR for cluster node traffic"
  type        = string
  default     = "10.42.0.0/16"
}

variable "droplet_image" {
  description = "Droplet image slug"
  type        = string
  default     = "ubuntu-24-04-x64"
}

variable "control_plane_size" {
  description = "Droplet size for the single control-plane node"
  type        = string
  default     = "s-2vcpu-4gb"
}

variable "worker_size" {
  description = "Droplet size for worker nodes"
  type        = string
  default     = "s-2vcpu-4gb"
}

variable "worker_count" {
  description = "Number of worker nodes"
  type        = number
  default     = 2
}

variable "admin_cidrs" {
  description = "CIDR blocks allowed to reach SSH and Kubernetes API"
  type        = list(string)
}

variable "create_ssh_key" {
  description = "Create a DigitalOcean SSH key from ssh_public_key_path"
  type        = bool
  default     = true
}

variable "ssh_public_key_path" {
  description = "Local public SSH key used when create_ssh_key is true"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_private_key_path" {
  description = "Local private SSH key path written to generated Ansible inventory"
  type        = string
  default     = "~/.ssh/id_ed25519"
}

variable "ssh_key_fingerprints" {
  description = "Existing DigitalOcean SSH key fingerprints used when create_ssh_key is false"
  type        = list(string)
  default     = []
}

variable "pod_cidr" {
  description = "Kubernetes pod CIDR passed to kubeadm and Cilium"
  type        = string
  default     = "10.244.0.0/16"
}

variable "service_cidr" {
  description = "Kubernetes service CIDR"
  type        = string
  default     = "10.96.0.0/12"
}

variable "kubernetes_minor_version" {
  description = "Kubernetes apt repository minor version"
  type        = string
  default     = "v1.36"
}
