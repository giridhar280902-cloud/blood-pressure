#!/bin/bash
# Run from repository root on the Mac after provisioning a dedicated Azure VM.
set -euo pipefail
: "${AZURE_IP:?Set AZURE_IP to your VM public IPv4 address}"
: "${SSH_KEY:?Set SSH_KEY to your downloaded private key path}"
AZURE_USER=${AZURE_USER:-azureuser}
[[ "$AZURE_IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Expected IPv4 address'; exit 1; }
remote="$AZURE_USER@$AZURE_IP"
sshcmd=(ssh -i "$SSH_KEY" "$remote")
for cmd in mvn docker kubectl terraform trivy python3; do command -v "$cmd" >/dev/null || { echo "Missing $cmd"; exit 1; }; done
# Use only a dedicated lab VM; do not modify an existing unrelated K3s installation.
"${sshcmd[@]}" "if ! sudo -n test -f /etc/rancher/k3s/k3s.yaml; then curl -sfL https://get.k3s.io -o /tmp/install-k3s.sh && sudo -n sh /tmp/install-k3s.sh server --tls-san '$AZURE_IP' --disable traefik --disable servicelb; fi; sudo -n k3s kubectl wait --for=condition=Ready node --all --timeout=180s"
arch=$("${sshcmd[@]}" uname -m)
case "$arch" in aarch64|arm64) platform=linux/arm64;; x86_64) platform=linux/amd64;; *) echo "Unsupported architecture: $arch"; exit 1;; esac
umask 077
mkdir -p "$HOME/.kube"
"${sshcmd[@]}" sudo -n cat /etc/rancher/k3s/k3s.yaml | sed "s/127\.0\.0\.1/$AZURE_IP/g" > "$HOME/.kube/bp-azure-admin.yaml"
chmod 600 "$HOME/.kube/bp-azure-admin.yaml"
kubectl --kubeconfig "$HOME/.kube/bp-azure-admin.yaml" get nodes -o wide
mvn clean verify
docker build --pull --platform "$platform" -t blood-pressure:azure-demo .
mkdir -p reports/security
rc=0
trivy image --scanners vuln --severity HIGH,CRITICAL --exit-code 42 --format table --output reports/security/azure-lab-scan.txt blood-pressure:azure-demo || rc=$?
cat reports/security/azure-lab-scan.txt
case "$rc" in 0|42) ;; *) echo 'Scanner execution failed'; exit "$rc";; esac
# Explicitly restricted lab only; never push this image to a registry as a release.
docker save blood-pressure:azure-demo | "${sshcmd[@]}" sudo -n k3s ctr images import -
terraform -chdir=terraform/azure init
terraform -chdir=terraform/azure validate
terraform -chdir=terraform/azure plan -out=azure-lab.tfplan
terraform -chdir=terraform/azure apply azure-lab.tfplan
kubectl --kubeconfig "$HOME/.kube/bp-azure-admin.yaml" -n bp-demo get deployments,pods,services -o wide
sh ci/azure-credentials.sh
printf '\nAzure VM platform: %s\nRestricted live: http://%s:30081\nRestricted preview: http://%s:30083\n' "$platform" "$AZURE_IP" "$AZURE_IP"
