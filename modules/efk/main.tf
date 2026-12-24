# deployment/kubernetes-manifests/efk-deployment: Elasticsearch (2-replica StatefulSet),
# fluentd on every node shipping container logs into it, Kibana on top. Fluentd's
# configuration is the upstream ConfigMap payload, byte-identical, under files/.

terraform {
  required_providers {
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

# --- elasticsearch ------------------------------------------------------------------------

resource "kubernetes_service_account" "elasticsearch_logging" {
  metadata {
    name      = "elasticsearch-logging"
    namespace = var.namespace
    labels = {
      k8s-app                           = "elasticsearch-logging"
      "kubernetes.io/cluster-service"   = "true"
      "addonmanager.kubernetes.io/mode" = "Reconcile"
    }
  }
}

resource "kubernetes_cluster_role" "elasticsearch_logging" {
  metadata {
    name = "elasticsearch-logging"
  }

  rule {
    api_groups = [""]
    resources  = ["services", "namespaces", "endpoints"]
    verbs      = ["get"]
  }
}

resource "kubernetes_cluster_role_binding" "elasticsearch_logging" {
  metadata {
    name = "elasticsearch-logging"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = kubernetes_cluster_role.elasticsearch_logging.metadata[0].name
  }
  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.elasticsearch_logging.metadata[0].name
    namespace = var.namespace
  }
}

resource "kubernetes_stateful_set" "elasticsearch_logging" {
  metadata {
    name      = "elasticsearch-logging"
    namespace = var.namespace
    labels    = { k8s-app = "elasticsearch-logging", version = "v6.2.4" }
  }

  spec {
    service_name = "elasticsearch-logging"
    replicas     = 2

    selector {
      match_labels = { k8s-app = "elasticsearch-logging", version = "v6.2.4" }
    }

    template {
      metadata {
        labels = { k8s-app = "elasticsearch-logging", version = "v6.2.4" }
      }

      spec {
        service_account_name = kubernetes_service_account.elasticsearch_logging.metadata[0].name

        container {
          name  = "elasticsearch-logging"
          image = "zhongyuanzhao000/gcr_io_google-containers_elasticsearch:v6.2.4"

          env {
            name = "NAMESPACE"
            value_from {
              field_ref {
                field_path = "metadata.namespace"
              }
            }
          }

          port {
            name           = "db"
            container_port = 9200
            protocol       = "TCP"
          }
          port {
            name           = "transport"
            container_port = 9300
            protocol       = "TCP"
          }

          resources {
            requests = { cpu = "100m" }
            limits   = { cpu = "1000m" }
          }

          volume_mount {
            name       = "elasticsearch-logging"
            mount_path = "/data"
          }
        }

        volume {
          name = "elasticsearch-logging"
          empty_dir {}
        }
      }
    }
  }
}

resource "kubernetes_service" "elasticsearch_logging" {
  metadata {
    name      = "elasticsearch-logging"
    namespace = var.namespace
    labels = {
      k8s-app                         = "elasticsearch-logging"
      "kubernetes.io/cluster-service" = "true"
      "kubernetes.io/name"            = "Elasticsearch"
    }
  }

  spec {
    selector = { k8s-app = "elasticsearch-logging" }

    port {
      name        = "db"
      port        = 9200
      target_port = "db"
      protocol    = "TCP"
    }
  }
}

# --- fluentd ------------------------------------------------------------------------------

resource "kubernetes_service_account" "fluentd_es" {
  metadata {
    name      = "fluentd-es"
    namespace = var.namespace
    labels    = { k8s-app = "fluentd-es" }
  }
}

resource "kubernetes_cluster_role" "fluentd_es" {
  metadata {
    name = "fluentd-es"
  }

  rule {
    api_groups = [""]
    resources  = ["namespaces", "pods"]
    verbs      = ["get", "watch", "list"]
  }
}

resource "kubernetes_cluster_role_binding" "fluentd_es" {
  metadata {
    name = "fluentd-es"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = kubernetes_cluster_role.fluentd_es.metadata[0].name
  }
  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.fluentd_es.metadata[0].name
    namespace = var.namespace
  }
}

resource "kubernetes_config_map" "fluentd_es_config" {
  metadata {
    name      = "fluentd-es-config-v0.1.4"
    namespace = var.namespace
  }

  data = {
    "system.conf"           = file("${path.module}/files/system.conf")
    "containers.input.conf" = file("${path.module}/files/containers.input.conf")
    "system.input.conf"     = file("${path.module}/files/system.input.conf")
    "forward.input.conf"    = file("${path.module}/files/forward.input.conf")
    "monitoring.conf"       = file("${path.module}/files/monitoring.conf")
    "output.conf"           = file("${path.module}/files/output.conf")
  }
}

resource "kubernetes_daemonset" "fluentd_es" {
  metadata {
    name      = "fluentd-es-v2.2.0"
    namespace = var.namespace
    labels    = { k8s-app = "fluentd-es", version = "v2.2.0" }
  }

  spec {
    selector {
      match_labels = { k8s-app = "fluentd-es", version = "v2.2.0" }
    }

    template {
      metadata {
        labels = { k8s-app = "fluentd-es", version = "v2.2.0" }
      }

      spec {
        service_account_name = kubernetes_service_account.fluentd_es.metadata[0].name
        node_selector        = { "beta.kubernetes.io/fluentd-ds-ready" = "true" }

        container {
          name  = "fluentd-es"
          image = "zhongyuanzhao000/gcr_io_google-containers_fluentd-elasticsearch:v2.2.0"

          env {
            name  = "FLUENTD_ARGS"
            value = "--no-supervisor -q"
          }

          resources {
            requests = { cpu = "100m", memory = "200Mi" }
            limits   = { memory = "500Mi" }
          }

          volume_mount {
            name       = "varlog"
            mount_path = "/var/log"
          }
          volume_mount {
            name       = "varlibdockercontainers"
            mount_path = "/var/lib/docker/containers"
            read_only  = true
          }
          volume_mount {
            name       = "config-volume"
            mount_path = "/etc/fluent/config.d"
          }
        }

        volume {
          name = "varlog"
          host_path {
            path = "/var/log"
          }
        }
        volume {
          name = "varlibdockercontainers"
          host_path {
            path = "/var/lib/docker/containers"
          }
        }
        volume {
          name = "config-volume"
          config_map {
            name = kubernetes_config_map.fluentd_es_config.metadata[0].name
          }
        }
      }
    }
  }
}

# --- kibana -------------------------------------------------------------------------------

resource "kubernetes_deployment" "kibana_logging" {
  metadata {
    name      = "kibana-logging"
    namespace = var.namespace
    labels    = { k8s-app = "kibana-logging" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { k8s-app = "kibana-logging" }
    }

    template {
      metadata {
        labels = { k8s-app = "kibana-logging" }
      }

      spec {
        container {
          name  = "kibana-logging"
          image = "zhongyuanzhao000/docker_elastic_co_kibana_kibana-oss:v6.2.4"

          env {
            name  = "ELASTICSEARCH_URL"
            value = "http://${kubernetes_service.elasticsearch_logging.metadata[0].name}:9200"
          }
          env {
            name  = "SERVER_BASEPATH"
            value = "/api/v1/namespaces/${var.namespace}/services/kibana-logging/proxy"
          }

          port {
            name           = "ui"
            container_port = 5601
            protocol       = "TCP"
          }

          resources {
            requests = { cpu = "100m" }
            limits   = { cpu = "1000m" }
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "kibana_logging" {
  metadata {
    name      = "kibana-logging"
    namespace = var.namespace
    labels    = { k8s-app = "kibana-logging", "kubernetes.io/name" = "Kibana" }
  }

  spec {
    selector = { k8s-app = "kibana-logging" }

    port {
      port        = 5601
      target_port = "ui"
      protocol    = "TCP"
    }
  }
}
