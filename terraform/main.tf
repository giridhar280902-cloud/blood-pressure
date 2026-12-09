terraform {
  required_version = ">= 1.5.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "2.37.1"
    }
  }
}

# Kubernetes provider

provider "kubernetes" {
  config_path    = pathexpand("~/.kube/config")
  config_context = "kind-bp-lab"
}

# Application namespace

resource "kubernetes_namespace_v1" "bp_demo" {
  metadata {
    name = "bp-demo"
  }

  lifecycle {
    prevent_destroy = true
  }
}

# Initial deployment configuration

locals {
  deployments = {
    bp-blue  = "mgiridhar17/blood-pressure:20"
    bp-green = "mgiridhar17/blood-pressure:22"
  }

  services = {
    bp-live    = "bp-blue"
    bp-preview = "bp-green"
  }
}

# Blue and Green deployments

resource "kubernetes_deployment_v1" "app" {
  for_each = local.deployments

  wait_for_rollout = true

  metadata {
    name      = each.key
    namespace = kubernetes_namespace_v1.bp_demo.metadata[0].name

    labels = {
      app = each.key
    }
  }

  spec {
    replicas                  = 1
    revision_history_limit    = 10
    progress_deadline_seconds = 600

    selector {
      match_labels = {
        app = each.key
      }
    }

    strategy {
      type = "RollingUpdate"

      rolling_update {
        max_surge       = "25%"
        max_unavailable = "25%"
      }
    }

    template {
      metadata {
        labels = {
          app = each.key
        }
      }

      spec {
        automount_service_account_token = false
        enable_service_links            = false

        container {
          name              = "blood-pressure"
          image             = each.value
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 8080
            protocol       = "TCP"
          }
        }
      }
    }
  }

  lifecycle {
    prevent_destroy = true

    # Application image versions are managed by Jenkins.
    ignore_changes = [
      spec[0].template[0].spec[0].container[0].image
    ]
  }
}

# Production and Preview services

resource "kubernetes_service_v1" "app" {
  for_each = local.services

  wait_for_load_balancer = false

  metadata {
    name      = each.key
    namespace = kubernetes_namespace_v1.bp_demo.metadata[0].name

    labels = {
      app = each.value
    }
  }

  spec {
    type = "ClusterIP"

    selector = {
      app = each.value
    }

    port {
      port        = 80
      target_port = "8080"
      protocol    = "TCP"
    }
  }

  lifecycle {
    prevent_destroy = true

    # Blue-green traffic switching is managed by Jenkins.
    ignore_changes = [
      spec[0].selector["app"]
    ]
  }
}

# Infrastructure outputs

output "namespace" {
  description = "Application Kubernetes namespace"
  value       = kubernetes_namespace_v1.bp_demo.metadata[0].name
}

output "deployments" {
  description = "Blue and Green application deployments"
  value       = keys(kubernetes_deployment_v1.app)
}

output "service_cluster_ips" {
  description = "Internal Kubernetes service IP addresses"

  value = {
    for name, service in kubernetes_service_v1.app :
    name => service.spec[0].cluster_ip
  }
}

output "service_selectors" {
  description = "Current Blue-Green service routing"

  value = {
    for name, service in kubernetes_service_v1.app :
    name => service.spec[0].selector
  }
}