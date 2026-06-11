#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

required_files=(
  "README.md"
  "infra/main.tf"
  "infra/variables.tf"
  "infra/outputs.tf"
  "infra/versions.tf"
  "infra/terraform.tfvars.example"
  "ansible/01-node-prereqs.yml"
  "ansible/02-bootstrap-control-plane.yml"
  "ansible/03-join-workers.yml"
  "ansible/inventory/example.ini"
  "kubernetes/ingress-nginx/values.yaml"
  "kubernetes/sample-app/deployment.yaml"
)

for file in "${required_files[@]}"; do
  if [[ ! -f "${repo_root}/${file}" ]]; then
    echo "missing required file: ${file}" >&2
    exit 1
  fi
done

if command -v tofu >/dev/null 2>&1; then
  (cd "${repo_root}/infra" && tofu fmt -check -recursive)
else
  echo "skip OpenTofu fmt check: tofu is not installed"
fi

if command -v terraform >/dev/null 2>&1; then
  (cd "${repo_root}/infra" && terraform fmt -check -recursive)
else
  echo "skip Terraform fmt check: terraform is not installed"
fi

if command -v ansible-playbook >/dev/null 2>&1; then
  ansible-playbook -i "${repo_root}/ansible/inventory/example.ini" --syntax-check "${repo_root}/ansible/01-node-prereqs.yml"
  ansible-playbook -i "${repo_root}/ansible/inventory/example.ini" --syntax-check "${repo_root}/ansible/02-bootstrap-control-plane.yml"
  ansible-playbook -i "${repo_root}/ansible/inventory/example.ini" --syntax-check "${repo_root}/ansible/03-join-workers.yml"
else
  echo "skip Ansible syntax check: ansible-playbook is not installed"
fi

echo "local checks completed"
