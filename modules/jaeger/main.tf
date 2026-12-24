# The Jaeger variant (k8s-with-jaeger/, docker-compose-with-jaeger.yml): one all-in-one
# pod and the four Services the upstream manifest fronts it with. The services report
# Zipkin-format spans to `zipkin:9411`.

terraform {
  required_providers {
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

locals {
  labels = {
    app                           = "jaeger"
    "app.kubernetes.io/name"      = "jaeger"
    "app.kubernetes.io/component" = "all-in-one"
  }
}

resource "kubernetes_deployment" "jaeger" {
  metadata {
    name      = "jaeger"
    namespace = var.namespace
    labels    = local.labels
  }

  spec {
    replicas = 1

    strategy {
      type = "Recreate"
    }

    selector {
      match_labels = { app = "jaeger" }
    }

    template {
      metadata {
        labels = local.labels
        annotations = {
          "prometheus.io/scrape" = "true"
          "prometheus.io/port"   = "16686"
        }
      }

      spec {
        container {
          name  = "jaeger"
          image = "jaegertracing/all-in-one"

          env {
            name  = "COLLECTOR_ZIPKIN_HTTP_PORT"
            value = "9411"
          }

          port {
            container_port = 5775
            protocol       = "UDP"
          }
          port {
            container_port = 6831
            protocol       = "UDP"
          }
          port {
            container_port = 6832
            protocol       = "UDP"
          }
          port {
            container_port = 5778
            protocol       = "TCP"
          }
          port {
            container_port = 16686
            protocol       = "TCP"
          }
          port {
            container_port = 9411
            protocol       = "TCP"
          }

          readiness_probe {
            http_get {
              path = "/"
              port = 14269
            }
            initial_delay_seconds = 5
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "jaeger_query" {
  metadata {
    name      = "jaeger-query"
    namespace = var.namespace
    labels    = merge(local.labels, { "app.kubernetes.io/component" = "query" })
  }

  spec {
    type     = "NodePort"
    selector = local.labels

    port {
      name      = "query-http"
      port      = 16686
      protocol  = "TCP"
      node_port = 32688
    }
  }
}

resource "kubernetes_service" "jaeger_collector" {
  metadata {
    name      = "jaeger-collector"
    namespace = var.namespace
    labels    = merge(local.labels, { "app.kubernetes.io/component" = "collector" })
  }

  spec {
    type     = "ClusterIP"
    selector = local.labels

    port {
      name        = "jaeger-collector-tchannel"
      port        = 14267
      target_port = 14267
      protocol    = "TCP"
    }
    port {
      name        = "jaeger-collector-http"
      port        = 14268
      target_port = 14268
      protocol    = "TCP"
    }
    port {
      name        = "jaeger-collector-zipkin"
      port        = 9411
      target_port = 9411
      protocol    = "TCP"
    }
  }
}

resource "kubernetes_service" "jaeger" {
  metadata {
    name      = "jaeger"
    namespace = var.namespace
    labels    = merge(local.labels, { "app.kubernetes.io/component" = "agent" })
  }

  spec {
    cluster_ip = "None"
    selector   = local.labels

    port {
      name        = "agent-zipkin-thrift"
      port        = 5775
      target_port = 5775
      protocol    = "UDP"
    }
    port {
      name        = "agent-compact"
      port        = 6831
      target_port = 6831
      protocol    = "UDP"
    }
    port {
      name        = "agent-binary"
      port        = 6832
      target_port = 6832
      protocol    = "UDP"
    }
    port {
      name        = "agent-config"
      port        = 5778
      target_port = 5778
      protocol    = "TCP"
    }
  }
}

resource "kubernetes_service" "zipkin" {
  metadata {
    name      = "zipkin"
    namespace = var.namespace
    labels    = merge(local.labels, { "app.kubernetes.io/component" = "zipkin" })
  }

  spec {
    cluster_ip = "None"
    selector   = local.labels

    port {
      name        = "jaeger-collector-zipkin"
      port        = 9411
      target_port = 9411
      protocol    = "TCP"
    }
  }
}
