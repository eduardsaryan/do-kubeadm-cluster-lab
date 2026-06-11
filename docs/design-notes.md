# Design Notes

This lab keeps infrastructure provisioning and cluster bootstrapping separate

OpenTofu creates the DigitalOcean resources. Ansible configures the nodes. kubeadm creates the Kubernetes control plane and worker join flow. Helm installs cluster add-ons after kubeconfig is available

## Current Shape

- one DigitalOcean VPC
- one control-plane droplet
- two worker droplets by default
- one DigitalOcean Load Balancer for application traffic
- one DigitalOcean Cloud Firewall attached by tag
- Cilium as the CNI
- ingress-nginx exposed through fixed NodePorts behind the DigitalOcean Load Balancer

## Why One App Load Balancer

The first version mirrors a small manual lab more than a highly available production cluster

The load balancer is for HTTP and HTTPS application traffic. The Kubernetes API is exposed directly on the control-plane droplet public IP and restricted by `admin_cidrs`

For more than one control-plane node, add a separate API load balancer and pass that endpoint to kubeadm. Do not reuse the app load balancer for this unless its target set and health checks are designed for API traffic

## Known Limits

- one control-plane node, so no API or etcd high availability
- no automated DigitalOcean CSI driver yet
- no DigitalOcean Cloud Controller Manager yet
- no GitOps controller yet
- no automatic DNS or TLS certificate flow yet
- no backup story for etcd yet
