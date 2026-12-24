# deployment/kubernetes-manifests/prometheus, as `kubectl apply -f` sees it: Prometheus with
# its rules, Alertmanager, Grafana, node-exporter on every node, kube-state-metrics, and
# alertsnitch (alert history into MySQL). Configuration data is the upstream ConfigMap
# payload, byte-identical, under files/.

terraform {
  required_providers {
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

locals {
  timezone = "/usr/share/zoneinfo/Asia/Shanghai"
}

# --- prometheus ---------------------------------------------------------------------------

resource "kubernetes_service_account" "prometheus" {
  metadata {
    name      = "prometheus"
    namespace = var.namespace
  }
}

resource "kubernetes_cluster_role" "prometheus" {
  metadata {
    name = "prometheus"
  }

  rule {
    api_groups = [""]
    resources  = ["nodes", "nodes/metrics", "services", "endpoints", "pods"]
    verbs      = ["get", "list", "watch"]
  }
  rule {
    api_groups = [""]
    resources  = ["configmaps"]
    verbs      = ["get"]
  }
  rule {
    non_resource_urls = ["/metrics"]
    verbs             = ["get"]
  }
}

resource "kubernetes_cluster_role_binding" "prometheus" {
  metadata {
    name = "prometheus"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = kubernetes_cluster_role.prometheus.metadata[0].name
  }
  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.prometheus.metadata[0].name
    namespace = var.namespace
  }
}

resource "kubernetes_config_map" "prometheus_config" {
  metadata {
    name      = "prometheus-config"
    namespace = var.namespace
  }

  data = {
    "prometheus.yml" = file("${path.module}/files/prometheus.yml")
  }
}

resource "kubernetes_config_map" "prometheus_rules" {
  metadata {
    name      = "prometheus-rules"
    namespace = var.namespace
  }

  data = {
    "pod.rules" = file("${path.module}/files/pod.rules")
  }
}

resource "kubernetes_deployment" "prometheus" {
  metadata {
    name      = "prometheus"
    namespace = var.namespace
    labels    = { app = "prometheus" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "prometheus" }
    }

    template {
      metadata {
        labels = { app = "prometheus" }
      }

      spec {
        service_account_name = kubernetes_service_account.prometheus.metadata[0].name

        container {
          name    = "prometheus"
          image   = "prom/prometheus:v2.0.0"
          command = ["/bin/prometheus"]
          args = [
            "--config.file=/etc/prometheus/prometheus.yml",
            "--storage.tsdb.path=/prometheus",
            "--storage.tsdb.retention=24h",
            "--web.enable-lifecycle",
          ]

          port {
            container_port = 9090
            protocol       = "TCP"
          }

          resources {
            requests = { cpu = "100m", memory = "100Mi" }
            limits   = { cpu = "200m", memory = "1000Mi" }
          }

          volume_mount {
            name       = "data"
            mount_path = "/prometheus"
          }
          volume_mount {
            name       = "config-volume"
            mount_path = "/etc/prometheus"
          }
          volume_mount {
            name       = "prometheus-rules"
            mount_path = "/etc/config/rules"
          }
        }

        volume {
          name = "timezone"
          host_path {
            path = local.timezone
          }
        }
        volume {
          name = "prometheus-rules"
          config_map {
            name = kubernetes_config_map.prometheus_rules.metadata[0].name
          }
        }
        volume {
          name = "data"
          empty_dir {}
        }
        volume {
          name = "config-volume"
          config_map {
            name = kubernetes_config_map.prometheus_config.metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "prometheus" {
  metadata {
    name      = "prometheus"
    namespace = var.namespace
    labels    = { app = "prometheus" }
  }

  spec {
    type     = "NodePort"
    selector = { app = "prometheus" }

    port {
      port        = 9090
      target_port = 9090
      node_port   = 30003
    }
  }
}

# --- alertmanager -------------------------------------------------------------------------

resource "kubernetes_config_map" "alertmanager_config" {
  metadata {
    name      = "alertmanager-config"
    namespace = var.namespace
  }

  data = {
    "alertmanager.yml" = file("${path.module}/files/alertmanager.yml")
  }
}

resource "kubernetes_deployment" "alertmanager" {
  metadata {
    name      = "alertmanager"
    namespace = var.namespace
    labels    = { k8s-app = "alertmanager" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { k8s-app = "alertmanager" }
    }

    template {
      metadata {
        labels = { k8s-app = "alertmanager" }
      }

      spec {
        container {
          name  = "prometheus-alertmanager"
          image = "prom/alertmanager:v0.14.0"
          args = [
            "--config.file=/etc/config/alertmanager.yml",
            "--storage.path=/data",
            "--web.external-url=/",
          ]

          port {
            container_port = 9093
          }

          resources {
            requests = { cpu = "10m", memory = "50Mi" }
            limits   = { cpu = "10m", memory = "50Mi" }
          }

          volume_mount {
            name       = "config-volume"
            mount_path = "/etc/config"
          }
        }

        volume {
          name = "config-volume"
          config_map {
            name = kubernetes_config_map.alertmanager_config.metadata[0].name
          }
        }
        volume {
          name = "timezone"
          host_path {
            path = local.timezone
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "alertmanager" {
  metadata {
    name      = "alertmanager"
    namespace = var.namespace
    labels    = { k8s-app = "alertmanager" }
  }

  spec {
    type     = "NodePort"
    selector = { k8s-app = "alertmanager" }

    port {
      port        = 9093
      target_port = 9093
      node_port   = 30004
    }
  }
}

# --- grafana ------------------------------------------------------------------------------

resource "kubernetes_deployment" "grafana_core" {
  metadata {
    name      = "grafana-core"
    namespace = var.namespace
    labels    = { app = "grafana", component = "core" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "grafana", component = "core" }
    }

    template {
      metadata {
        labels = { app = "grafana", component = "core" }
      }

      spec {
        container {
          name  = "grafana-core"
          image = "grafana/grafana:5.0.0"

          env {
            name  = "GF_AUTH_BASIC_ENABLED"
            value = "true"
          }
          env {
            name  = "GF_AUTH_ANONYMOUS_ENABLED"
            value = "false"
          }

          resources {
            requests = { cpu = "100m", memory = "100Mi" }
            limits   = { cpu = "100m", memory = "100Mi" }
          }

          volume_mount {
            name       = "grafana-persistent-storage"
            mount_path = "/var"
          }
        }

        volume {
          name = "timezone"
          host_path {
            path = local.timezone
          }
        }
        volume {
          name = "grafana-persistent-storage"
          empty_dir {}
        }
      }
    }
  }
}

resource "kubernetes_service" "grafana" {
  metadata {
    name      = "grafana"
    namespace = var.namespace
    labels    = { app = "grafana", component = "core" }
  }

  spec {
    type     = "NodePort"
    selector = { app = "grafana", component = "core" }

    port {
      port      = 3000
      node_port = 31000
    }
  }
}

# --- node-exporter ------------------------------------------------------------------------

resource "kubernetes_daemonset" "node_exporter" {
  metadata {
    name      = "node-exporter"
    namespace = var.namespace
    labels    = { k8s-app = "node-exporter" }
  }

  spec {
    selector {
      match_labels = { k8s-app = "node-exporter" }
    }

    template {
      metadata {
        labels = { k8s-app = "node-exporter" }
      }

      spec {
        container {
          name  = "node-exporter"
          image = "prom/node-exporter"

          port {
            name           = "scrape"
            container_port = 9100
            host_port      = 9100
            protocol       = "TCP"
          }
        }

        toleration {
          key      = "node-role.kubernetes.io/master"
          operator = "Exists"
          effect   = "NoSchedule"
        }

        volume {
          name = "timezone"
          host_path {
            path = local.timezone
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "node_exporter" {
  metadata {
    name      = "node-exporter"
    namespace = var.namespace
    labels    = { k8s-app = "node-exporter" }
    annotations = {
      "prometheus.io/scrape" = "true"
    }
  }

  spec {
    selector = { k8s-app = "node-exporter" }

    port {
      port        = 9100
      target_port = 9100
      protocol    = "TCP"
    }
  }
}

# --- kube-state-metrics -------------------------------------------------------------------

resource "kubernetes_service_account" "kube_state_metrics" {
  metadata {
    name      = "kube-state-metrics"
    namespace = var.namespace
  }
}

resource "kubernetes_cluster_role" "kube_state_metrics" {
  metadata {
    name = "kube-state-metrics"
  }

  rule {
    api_groups = [""]
    resources = [
      "configmaps", "secrets", "nodes", "pods", "services", "resourcequotas",
      "replicationcontrollers", "limitranges", "persistentvolumeclaims",
      "persistentvolumes", "namespaces", "endpoints",
    ]
    verbs = ["list", "watch"]
  }
  rule {
    api_groups = ["extensions"]
    resources  = ["daemonsets", "deployments", "replicasets", "ingresses"]
    verbs      = ["list", "watch"]
  }
  rule {
    api_groups = ["apps"]
    resources  = ["statefulsets", "daemonsets", "deployments", "replicasets"]
    verbs      = ["list", "watch"]
  }
  rule {
    api_groups = ["batch"]
    resources  = ["cronjobs", "jobs"]
    verbs      = ["list", "watch"]
  }
  rule {
    api_groups = ["autoscaling"]
    resources  = ["horizontalpodautoscalers"]
    verbs      = ["list", "watch"]
  }
  rule {
    api_groups = ["authentication.k8s.io"]
    resources  = ["tokenreviews"]
    verbs      = ["create"]
  }
  rule {
    api_groups = ["authorization.k8s.io"]
    resources  = ["subjectaccessreviews"]
    verbs      = ["create"]
  }
  rule {
    api_groups = ["policy"]
    resources  = ["poddisruptionbudgets"]
    verbs      = ["list", "watch"]
  }
  rule {
    api_groups = ["certificates.k8s.io"]
    resources  = ["certificatesigningrequests"]
    verbs      = ["list", "watch"]
  }
  rule {
    api_groups = ["storage.k8s.io"]
    resources  = ["storageclasses", "volumeattachments"]
    verbs      = ["list", "watch"]
  }
  rule {
    api_groups = ["admissionregistration.k8s.io"]
    resources  = ["mutatingwebhookconfigurations", "validatingwebhookconfigurations"]
    verbs      = ["list", "watch"]
  }
  rule {
    api_groups = ["networking.k8s.io"]
    resources  = ["networkpolicies"]
    verbs      = ["list", "watch"]
  }
}

resource "kubernetes_cluster_role_binding" "kube_state_metrics" {
  metadata {
    name = "kube-state-metrics"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = kubernetes_cluster_role.kube_state_metrics.metadata[0].name
  }
  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.kube_state_metrics.metadata[0].name
    namespace = var.namespace
  }
}

resource "kubernetes_deployment" "kube_state_metrics" {
  metadata {
    name      = "kube-state-metrics"
    namespace = var.namespace
    labels    = { "app.kubernetes.io/name" = "kube-state-metrics" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { "app.kubernetes.io/name" = "kube-state-metrics" }
    }

    template {
      metadata {
        labels = { "app.kubernetes.io/name" = "kube-state-metrics" }
      }

      spec {
        service_account_name = kubernetes_service_account.kube_state_metrics.metadata[0].name
        node_selector        = { "kubernetes.io/os" = "linux" }

        container {
          name  = "kube-state-metrics"
          image = "quay.io/coreos/kube-state-metrics:v1.9.8"

          port {
            name           = "http-metrics"
            container_port = 8080
          }
          port {
            name           = "telemetry"
            container_port = 8081
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "kube_state_metrics" {
  metadata {
    name      = "kube-state-metrics"
    namespace = var.namespace
    labels    = { "app.kubernetes.io/name" = "kube-state-metrics" }
  }

  spec {
    selector = { "app.kubernetes.io/name" = "kube-state-metrics" }

    port {
      name        = "http-metrics"
      port        = 8080
      target_port = "http-metrics"
    }
    port {
      name        = "telemetry"
      port        = 8081
      target_port = "telemetry"
    }
  }
}

# --- alertsnitch: alert history into MySQL ------------------------------------------------

resource "kubernetes_deployment" "alertsnitch_mysql" {
  metadata {
    name      = "alertsnitch-mysql"
    namespace = var.namespace
    labels    = { app = "alertsnitch-mysql" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "alertsnitch-mysql" }
    }

    template {
      metadata {
        labels = { app = "alertsnitch-mysql" }
      }

      spec {
        container {
          name  = "alertsnitch-mysql"
          image = "569107519/alertsnitch-mysql:v1.0"

          env {
            name  = "MYSQL_ROOT_PASSWORD"
            value = "root"
          }
          env {
            name  = "MYSQL_DATABASE"
            value = "alertsnitch"
          }

          port {
            container_port = 3306
          }

          resources {
            requests = { cpu = "50m", memory = "100Mi" }
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "alertsnitch_mysql" {
  metadata {
    name      = "alertsnitch-mysql"
    namespace = var.namespace
    labels    = { app = "alertsnitch-mysql" }
  }

  spec {
    selector = { app = "alertsnitch-mysql" }

    port {
      port = 3306
    }
  }
}

resource "kubernetes_deployment" "alertsnitch" {
  metadata {
    name      = "alertsnitch"
    namespace = var.namespace
    labels    = { app = "alertsnitch" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "alertsnitch" }
    }

    template {
      metadata {
        labels = { app = "alertsnitch" }
      }

      spec {
        container {
          name  = "alertsnitch"
          image = "registry.gitlab.com/yakshaving.art/alertsnitch"

          env {
            name  = "ALERTSNITCH_BACKEND"
            value = "mysql"
          }
          env {
            name  = "ALERTSNITCH_DSN"
            value = "root:root@tcp(${kubernetes_service.alertsnitch_mysql.metadata[0].name}:3306)/alertsnitch"
          }

          port {
            name           = "http"
            container_port = 9567
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "alertsnitch" {
  metadata {
    name      = "alertsnitch"
    namespace = var.namespace
    labels    = { app = "alertsnitch" }
  }

  spec {
    selector = { app = "alertsnitch" }

    port {
      name        = "http"
      port        = 9567
      target_port = "http"
    }
  }
}
