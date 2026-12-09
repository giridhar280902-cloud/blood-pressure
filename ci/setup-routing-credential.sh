#!/usr/bin/env bash
set -euo pipefail
umask 077
NS=bp-azure-demo
CTX=kind-bp-lab
kubectl --context "$CTX" apply -f - <<YAML
apiVersion: v1
kind: ServiceAccount
metadata:
  name: jenkins-routing
  namespace: $NS
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: jenkins-routing
  namespace: $NS
rules:
  - apiGroups: [""]
    resources: ["services"]
    resourceNames: ["bp-live", "bp-preview"]
    verbs: ["get", "patch"]
  - apiGroups: [""]
    resources: ["pods"]
    resourceNames: ["route-check"]
    verbs: ["get"]
  - apiGroups: [""]
    resources: ["pods/exec"]
    resourceNames: ["route-check"]
    verbs: ["get", "create"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: jenkins-routing
  namespace: $NS
subjects:
  - kind: ServiceAccount
    name: jenkins-routing
    namespace: $NS
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: jenkins-routing
YAML
CA=$(kubectl --context "$CTX" config view --raw --flatten --minify -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
test -n "$CA"
TOKEN=$(kubectl --context "$CTX" -n "$NS" create token jenkins-routing --duration=8h)
mkdir -p "$HOME/.kube"
FILE="$HOME/.kube/bp-azure-routing-jenkins.yaml"
cat > "$FILE" <<YAML
apiVersion: v1
kind: Config
clusters:
- name: bp-lab
  cluster:
    server: https://bp-lab-control-plane:6443
    certificate-authority-data: $CA
users:
- name: jenkins-routing
  user:
    token: $TOKEN
contexts:
- name: routing
  context:
    cluster: bp-lab
    user: jenkins-routing
    namespace: $NS
current-context: routing
YAML
chmod 600 "$FILE"
# Jenkins and the kind node must share the kind Docker network.
if ! docker inspect jenkins --format '{{json .NetworkSettings.Networks}}' | grep -q '"kind"'; then
  docker network connect kind jenkins
fi
printf 'Upload secret file: %s\n' "$FILE"
printf 'Credential ID: kubernetes-bp-azure-routing\n'
