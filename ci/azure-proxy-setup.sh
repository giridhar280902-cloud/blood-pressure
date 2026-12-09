#!/usr/bin/env bash
set -euo pipefail

kubectl config use-context kind-bp-lab

NS=bp-azure-demo

kubectl create namespace "$NS" \
  --dry-run=client -o yaml | kubectl apply -f -

for COLOR in blue green; do

  if [ "$COLOR" = blue ]; then
    HOST=pressure-blue-b0hhbrf5b4cuhwaz.denmarkeast-01.azurewebsites.net
    SERVICE=bp-live
  else
    HOST=pressure-green-g7evakateyg6crfy.denmarkeast-01.azurewebsites.net
    SERVICE=bp-preview
  fi

  kubectl apply -f - <<YAML
apiVersion: v1
kind: ConfigMap
metadata:
  name: proxy-$COLOR
  namespace: $NS
data:
  default.conf: |
    server {
      listen 8080;
      location / {
        proxy_pass https://$HOST;
        proxy_set_header Host $HOST;
        proxy_ssl_server_name on;
        proxy_ssl_name $HOST;
        proxy_ssl_verify on;
        proxy_ssl_verify_depth 5;
        proxy_ssl_trusted_certificate /etc/ssl/certs/ca-certificates.crt;
        add_header X-Pressure-Environment $COLOR always;
      }
    }
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: bp-$COLOR
  namespace: $NS
spec:
  replicas: 1
  selector:
    matchLabels:
      app: bp-$COLOR
  template:
    metadata:
      labels:
        app: bp-$COLOR
    spec:
      containers:
        - name: proxy
          image: nginx:stable-alpine
          ports:
            - containerPort: 8080
          volumeMounts:
            - name: config
              mountPath: /etc/nginx/conf.d/default.conf
              subPath: default.conf
      volumes:
        - name: config
          configMap:
            name: proxy-$COLOR
---
apiVersion: v1
kind: Service
metadata:
  name: $SERVICE
  namespace: $NS
spec:
  selector:
    app: bp-$COLOR
  ports:
    - port: 80
      targetPort: 8080
  type: ClusterIP
YAML

done

kubectl rollout status deployment/bp-blue -n "$NS" --timeout=120s
kubectl rollout status deployment/bp-green -n "$NS" --timeout=120s

kubectl get deployments,pods,svc -n "$NS"
