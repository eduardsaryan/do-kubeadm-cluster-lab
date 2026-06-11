# DigitalOcean kubeadm Cluster Lab

Disposable Kubernetes cluster on DigitalOcean Droplets, built with kubeadm

This repo turns a manual Kubernetes install into a repeatable lab. It creates the DigitalOcean infrastructure with OpenTofu, prepares the nodes with Ansible, bootstraps Kubernetes with kubeadm, and installs the first cluster add-ons with Helm

README is the source of truth. Follow it from top to bottom for a first deployment

## What It Creates

- one DigitalOcean VPC
- one Ubuntu control-plane Droplet
- two Ubuntu worker Droplets
- one DigitalOcean Load Balancer for HTTP and HTTPS app traffic
- one DigitalOcean Cloud Firewall attached by tag
- containerd on every node
- kubelet, kubeadm, and kubectl on every node
- one kubeadm control plane
- Cilium CNI
- ingress-nginx exposed through fixed NodePorts
- a small nginx sample app behind the DigitalOcean Load Balancer

## Default Settings

| Setting | Default |
| --- | --- |
| region | `fra1` |
| VPC CIDR | `10.42.0.0/16` |
| Droplet image | `ubuntu-24-04-x64` |
| control-plane size | `s-2vcpu-4gb` |
| worker size | `s-2vcpu-4gb` |
| workers | `2` |
| Kubernetes apt repo | `v1.36` |
| pod CIDR | `10.244.0.0/16` |
| service CIDR | `10.96.0.0/12` |
| app Load Balancer port 80 | node port `30080` |
| app Load Balancer port 443 | node port `30443` |

## Prerequisites

Use a test DigitalOcean account or project. This lab creates billable resources

Required local tools:

- OpenTofu 1.10 or newer
- Ansible
- kubectl
- Helm
- curl
- SSH client
- Terraform 1.10 or newer only if you want compatibility checks

Required DigitalOcean access:

- a DigitalOcean API token
- permission to create Droplets, VPCs, SSH keys, firewalls, and load balancers
- enough quota for three Droplets and one Load Balancer in the selected region

Required local SSH setup:

- one SSH key pair for root access to the Droplets
- your current public IP address for the `admin_cidrs` firewall rule

## Install Local Tools

### macOS

Install Homebrew if it is not installed:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Install tools:

```bash
brew install opentofu ansible kubernetes-cli helm curl
```

Optional Terraform compatibility path:

```bash
brew tap hashicorp/tap
brew install hashicorp/tap/terraform
```

Check tools:

```bash
tofu version
ansible --version
kubectl version --client
helm version
curl --version
```

### Debian or Ubuntu

Install base packages:

```bash
sudo apt-get update
sudo apt-get install -y curl gpg ca-certificates lsb-release openssh-client pipx
pipx ensurepath
export PATH="$HOME/.local/bin:$PATH"
```

Install OpenTofu from the official package installer:

```bash
curl --proto '=https' --tlsv1.2 -fsSL https://get.opentofu.org/install-opentofu.sh -o install-opentofu.sh
chmod +x install-opentofu.sh
./install-opentofu.sh --install-method deb
rm -f install-opentofu.sh
```

Install Ansible:

```bash
pipx install --include-deps ansible
```

Install kubectl:

```bash
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.36/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.36/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list
sudo apt-get update
sudo apt-get install -y kubectl
```

Install Helm:

```bash
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

Check tools:

```bash
tofu version
ansible --version
kubectl version --client
helm version
curl --version
```

## DigitalOcean Token

Create a DigitalOcean API token with write access to the resources in this lab

Export it before running OpenTofu:

```bash
export DIGITALOCEAN_TOKEN="replace-me"
```

Check that the variable is present:

```bash
test -n "$DIGITALOCEAN_TOKEN" && echo "DIGITALOCEAN_TOKEN is set"
```

Do not commit tokens or local `terraform.tfvars` files

## SSH Key

Create a key if you do not already have one for lab infrastructure:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -C do-kubeadm-lab
```

If the key already exists, skip this step

The default OpenTofu config uploads `~/.ssh/id_ed25519.pub` to DigitalOcean and writes `~/.ssh/id_ed25519` into the generated Ansible inventory

If you want to use an SSH key that already exists in DigitalOcean, set these values in `infra/terraform.tfvars`:

```hcl
create_ssh_key       = false
ssh_key_fingerprints = ["SHA256:replace-me"]
ssh_private_key_path = "~/.ssh/id_ed25519"
```

You can find existing fingerprints in the DigitalOcean control panel under `Settings -> Security -> SSH keys`

## Configure The Lab

Start from the repo root:

```bash
cd do-kubeadm-cluster-lab
```

Run local checks:

```bash
./scripts/check-local.sh
```

Create local OpenTofu variables:

```bash
cd infra
cp terraform.tfvars.example terraform.tfvars
```

Find your public IPv4 address:

```bash
curl -4 https://ifconfig.me
```

Edit `terraform.tfvars` before applying:

- replace `admin_cidrs` with your current public IP as a `/32`
- change `region` if you do not want `fra1`
- change Droplet sizes if needed
- keep `worker_count = 2` for the first run

Example:

```hcl
admin_cidrs = ["198.51.100.25/32"]
```

`admin_cidrs` is intentionally required. Do not set it to `["0.0.0.0/0"]` for normal use because that exposes SSH and the Kubernetes API to the internet

## Create DigitalOcean Infrastructure

From `infra/`:

```bash
tofu init
tofu fmt -recursive
tofu validate
tofu plan -out plan.out
```

Review the plan. It should create three Droplets, one VPC, one firewall, one SSH key if enabled, tags, and one Load Balancer

Apply only after review:

```bash
tofu apply plan.out
```

Write the generated Ansible inventory:

```bash
tofu output -raw ansible_inventory > ../ansible/inventory/generated.ini
```

Check the important outputs:

```bash
tofu output control_plane_public_ip
tofu output app_load_balancer_ip
```

## Prepare Nodes

Return to the repo root:

```bash
cd ..
```

Test SSH through Ansible:

```bash
ansible -i ansible/inventory/generated.ini kube_cluster -m ping
```

Install node prerequisites:

```bash
ansible-playbook -i ansible/inventory/generated.ini ansible/01-node-prereqs.yml
```

This playbook installs containerd, kubelet, kubeadm, kubectl, disables swap, sets kernel networking sysctls, and pins kubelet to each Droplet private VPC IP

## Bootstrap Kubernetes

Create the control plane:

```bash
ansible-playbook -i ansible/inventory/generated.ini ansible/02-bootstrap-control-plane.yml
```

Join the workers:

```bash
ansible-playbook -i ansible/inventory/generated.ini ansible/03-join-workers.yml
```

Use the fetched kubeconfig locally:

```bash
export KUBECONFIG="$PWD/kubeconfig/admin.conf"
kubectl get nodes -o wide
```

At this point nodes may show `NotReady`. That is normal until the CNI is installed

## Install Cilium

Install Cilium with Helm:

```bash
helm repo add cilium https://helm.cilium.io/
helm repo update
helm upgrade --install cilium cilium/cilium \
  --version 1.18.0 \
  --namespace kube-system \
  --set ipam.mode=kubernetes \
  --set kubeProxyReplacement=false
```

Wait for Cilium:

```bash
kubectl -n kube-system rollout status ds/cilium --timeout=5m
kubectl get nodes -o wide
```

Expected result:

- all three nodes become `Ready`
- CoreDNS pods move to `Running`

## Install ingress-nginx

The DigitalOcean Load Balancer forwards:

- public `80` to node port `30080`
- public `443` to node port `30443`

Install ingress-nginx with the values file in this repo:

```bash
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace \
  -f kubernetes/ingress-nginx/values.yaml
```

Wait for the controller:

```bash
kubectl -n ingress-nginx rollout status deployment/ingress-nginx-controller --timeout=5m
kubectl -n ingress-nginx get svc ingress-nginx-controller
```

The service should show `80:30080/TCP` and `443:30443/TCP`

## Deploy The Sample App

Apply the manifests:

```bash
kubectl apply -f kubernetes/sample-app/
```

Check status:

```bash
kubectl -n kubeadm-lab get pods,svc,ingress -o wide
```

Get the public Load Balancer IP:

```bash
APP_LB_IP="$(cd infra && tofu output -raw app_load_balancer_ip)"
echo "$APP_LB_IP"
```

Test HTTP:

```bash
curl -I "http://${APP_LB_IP}/"
```

Expected result:

```text
HTTP/1.1 200 OK
```

## Useful Checks

Cluster overview:

```bash
kubectl get nodes -o wide
kubectl get pods -A -o wide
```

kubeadm version on nodes:

```bash
ansible -i ansible/inventory/generated.ini kube_cluster -m command -a "kubeadm version -o short"
```

containerd status:

```bash
ansible -i ansible/inventory/generated.ini kube_cluster -m command -a "systemctl is-active containerd"
```

Firewall and Load Balancer outputs:

```bash
cd infra
tofu output
```

## Cleanup

From the repo root, remove Kubernetes workloads if the cluster is still reachable:

```bash
export KUBECONFIG="$PWD/kubeconfig/admin.conf"
kubectl delete -f kubernetes/sample-app/ --ignore-not-found
helm uninstall ingress-nginx -n ingress-nginx || true
helm uninstall cilium -n kube-system || true
```

Destroy DigitalOcean resources:

```bash
cd infra
tofu destroy
```

Check the DigitalOcean control panel after cleanup. Interrupted destroys can leave Load Balancers, Droplets, or firewalls behind

## Current Limits

- single control-plane node
- no etcd backup automation
- no DigitalOcean CSI driver yet
- no DigitalOcean Cloud Controller Manager yet
- no automated DNS or TLS yet
- no GitOps controller yet

The app Load Balancer is not the Kubernetes API endpoint. For a multi-control-plane version, add a separate API Load Balancer and pass that endpoint to kubeadm

## Troubleshooting

Start with [docs/troubleshooting.md](docs/troubleshooting.md)

Common first checks:

```bash
ansible -i ansible/inventory/generated.ini kube_cluster -m ping
kubectl get nodes -o wide
kubectl -n kube-system get pods -o wide
```

## References

- Kubernetes kubeadm install docs: https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/
- Kubernetes kubeadm cluster creation docs: https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/
- DigitalOcean Terraform Droplet resource: https://docs.digitalocean.com/reference/terraform/reference/resources/droplet/
- DigitalOcean Terraform Load Balancer resource: https://docs.digitalocean.com/reference/terraform/reference/resources/loadbalancer/
- DigitalOcean Terraform Firewall resource: https://docs.digitalocean.com/reference/terraform/reference/resources/firewall/
- Cilium kubeadm install docs: https://docs.cilium.io/en/stable/installation/k8s-install-kubeadm/
