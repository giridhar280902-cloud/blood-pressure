#!/bin/sh
set -eu
umask 077
admin="$HOME/.kube/bp-azure-admin.yaml"
out="$HOME/.kube/bp-azure-jenkins.yaml"
ca=$(mktemp)
trap 'rm -f "$ca"' EXIT
kubectl --kubeconfig "$admin" apply -f terraform/azure/jenkins-rbac.yaml
server=$(kubectl --kubeconfig "$admin" config view --raw --minify -o jsonpath='{.clusters[0].cluster.server}')
kubectl --kubeconfig "$admin" config view --raw --minify -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | python3 -c 'import sys,base64; sys.stdout.buffer.write(base64.b64decode(sys.stdin.read()))' > "$ca"
token=$(kubectl --kubeconfig "$admin" -n bp-demo create token jenkins-deployer --duration=8h)
rm -f "$out"
kubectl --kubeconfig "$out" config set-cluster azure-lab --server="$server" --certificate-authority="$ca" --embed-certs=true
kubectl --kubeconfig "$out" config set-credentials jenkins-deployer --token="$token"
kubectl --kubeconfig "$out" config set-context azure-lab --cluster=azure-lab --user=jenkins-deployer --namespace=bp-demo
kubectl --kubeconfig "$out" config use-context azure-lab
kubectl --kubeconfig "$out" get deployments,services -n bp-demo
chmod 600 "$out"
printf 'Upload this file as a Jenkins Secret file: %s\n' "$out"
