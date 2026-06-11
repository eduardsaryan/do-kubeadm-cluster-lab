# Troubleshooting

## SSH fails

Check that `admin_cidrs` contains your current public IP as a `/32`

```bash
curl -4 ifconfig.me
```

Then update `infra/terraform.tfvars` and run:

```bash
cd infra
tofu plan
tofu apply
```

## kubeadm init fails

Check containerd, kubelet, and swap first:

```bash
ssh root@CONTROL_PLANE_PUBLIC_IP
systemctl status containerd --no-pager
systemctl status kubelet --no-pager
swapon --show
journalctl -u kubelet -n 80 --no-pager
```

Common causes:

- swap is still enabled
- containerd is not using the systemd cgroup driver
- the Kubernetes apt repository version is wrong
- firewall rules block node traffic inside the VPC

## Nodes stay NotReady

Before Cilium is installed, this is expected

After Cilium install, check:

```bash
export KUBECONFIG="$PWD/kubeconfig/admin.conf"
kubectl -n kube-system get pods -o wide
kubectl get nodes -o wide
```

If Cilium pods are not ready, check:

```bash
kubectl -n kube-system describe pod -l k8s-app=cilium
```

## Load balancer does not answer HTTP

The DigitalOcean Load Balancer forwards port `80` to NodePort `30080`. ingress-nginx must be installed with the values file in this repo

Check the service:

```bash
kubectl -n ingress-nginx get svc ingress-nginx-controller
```

Expected ports include:

```text
80:30080/TCP
443:30443/TCP
```

Check the sample app:

```bash
kubectl -n kubeadm-lab get pods,svc,ingress
curl -I "http://APP_LOAD_BALANCER_IP/"
```
