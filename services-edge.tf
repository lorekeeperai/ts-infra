# train-ticket services: edge
#
# The two entry points (gateway, UI) and the services outside any domain.
#
# One literal `kubernetes_deployment` + `kubernetes_service` per service, rendered from
# deployment/kubernetes-manifests/quickstart-k8s/yamls/{deploy.yaml.sample,svc.yaml} in
# the train-ticket monorepo @ 313886e9. The names are literal on purpose: a name a
# resource *provisions* is what Lorekeeper matches against the code space that IS that
# service (TD27), and it reads only a literal. The tracing agent from sw_deploy.yaml.sample
# is the same Deployment with `tracing = "skywalking"`; see locals.tf.


# Spring Cloud Gateway. NodePort 30467 is the API entry point; the UI calls
# it, and the Istio VirtualService in mesh.tf is the alternative front door.
resource "kubernetes_deployment" "ts_gateway_service" {
  metadata {
    name      = "ts-gateway-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-gateway-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-gateway-service" }
    }

    template {
      metadata {
        labels = { app = "ts-gateway-service" }
      }

      spec {
        dynamic "volume" {
          for_each = local.skywalking ? [1] : []
          content {
            name = "skywalking-agent"
            empty_dir {}
          }
        }

        dynamic "init_container" {
          for_each = local.skywalking ? [1] : []
          content {
            name    = "agent-container"
            image   = var.skywalking_agent_image
            command = ["/bin/sh"]
            args    = ["-c", "cp -R /skywalking/agent /agent/"]

            volume_mount {
              name       = "skywalking-agent"
              mount_path = "/agent"
            }
          }
        }

        container {
          name              = "ts-gateway-service"
          image             = "${var.image_registry}/ts-gateway-service:${var.image_tags["ts-gateway-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18888
          }

          env {
            name = "NODE_IP"
            value_from {
              field_ref {
                field_path = "status.hostIP"
              }
            }
          }

          dynamic "env" {
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-gateway-service" }) : {}
            content {
              name  = env.key
              value = env.value
            }
          }

          dynamic "volume_mount" {
            for_each = local.skywalking ? [1] : []
            content {
              name       = "skywalking-agent"
              mount_path = "/skywalking"
            }
          }

          env_from {
            config_map_ref {
              name = local.nacos_config_map
            }
          }

          resources {
            requests = local.service_requests
            limits   = local.service_limits
          }

          readiness_probe {
            tcp_socket {
              port = 18888
            }
            initial_delay_seconds = 60
            period_seconds        = 10
            timeout_seconds       = 5
          }
        }
      }
    }
  }

  depends_on = [helm_release.nacos, helm_release.rabbitmq]
}

resource "kubernetes_service" "ts_gateway_service" {
  metadata {
    name      = "ts-gateway-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-gateway-service" })
  }

  spec {
    selector = { app = "ts-gateway-service" }
    type     = "NodePort"

    port {
      name      = "http"
      port      = 18888
      node_port = 30467
    }
  }
}

# Static frontend (nginx). No Nacos registration, no NODE_IP, smaller requests.
resource "kubernetes_deployment" "ts_ui_dashboard" {
  metadata {
    name      = "ts-ui-dashboard"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-ui-dashboard" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-ui-dashboard" }
    }

    template {
      metadata {
        labels = { app = "ts-ui-dashboard" }
      }

      spec {
        container {
          name              = "ts-ui-dashboard"
          image             = "${var.image_registry}/ts-ui-dashboard:${var.image_tags["ts-ui-dashboard"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 8080
          }

          resources {
            requests = { cpu = "50m", memory = "100Mi" }
            limits   = { cpu = "500m", memory = "500Mi" }
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "ts_ui_dashboard" {
  metadata {
    name      = "ts-ui-dashboard"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-ui-dashboard" })
  }

  spec {
    selector = { app = "ts-ui-dashboard" }
    type     = "NodePort"

    port {
      name      = "http"
      port      = 8080
      node_port = 32677
    }
  }
}

resource "kubernetes_deployment" "ts_news_service" {
  metadata {
    name      = "ts-news-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-news-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-news-service" }
    }

    template {
      metadata {
        labels = { app = "ts-news-service" }
      }

      spec {
        dynamic "volume" {
          for_each = local.skywalking ? [1] : []
          content {
            name = "skywalking-agent"
            empty_dir {}
          }
        }

        dynamic "init_container" {
          for_each = local.skywalking ? [1] : []
          content {
            name    = "agent-container"
            image   = var.skywalking_agent_image
            command = ["/bin/sh"]
            args    = ["-c", "cp -R /skywalking/agent /agent/"]

            volume_mount {
              name       = "skywalking-agent"
              mount_path = "/agent"
            }
          }
        }

        container {
          name              = "ts-news-service"
          image             = "${var.image_registry}/ts-news-service:${var.image_tags["ts-news-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 12862
          }

          env {
            name = "NODE_IP"
            value_from {
              field_ref {
                field_path = "status.hostIP"
              }
            }
          }

          dynamic "env" {
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-news-service" }) : {}
            content {
              name  = env.key
              value = env.value
            }
          }

          dynamic "volume_mount" {
            for_each = local.skywalking ? [1] : []
            content {
              name       = "skywalking-agent"
              mount_path = "/skywalking"
            }
          }

          env_from {
            config_map_ref {
              name = local.nacos_config_map
            }
          }

          resources {
            requests = local.service_requests
            limits   = local.service_limits
          }

          readiness_probe {
            tcp_socket {
              port = 12862
            }
            initial_delay_seconds = 60
            period_seconds        = 10
            timeout_seconds       = 5
          }
        }
      }
    }
  }

  depends_on = [helm_release.nacos, helm_release.rabbitmq]
}

resource "kubernetes_service" "ts_news_service" {
  metadata {
    name      = "ts-news-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-news-service" })
  }

  spec {
    selector = { app = "ts-news-service" }

    port {
      name = "http"
      port = 12862
    }
  }
}

# Consumes rabbitmq_queue.email and sends the mail.
resource "kubernetes_deployment" "ts_notification_service" {
  metadata {
    name      = "ts-notification-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-notification-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-notification-service" }
    }

    template {
      metadata {
        labels = { app = "ts-notification-service" }
      }

      spec {
        dynamic "volume" {
          for_each = local.skywalking ? [1] : []
          content {
            name = "skywalking-agent"
            empty_dir {}
          }
        }

        dynamic "init_container" {
          for_each = local.skywalking ? [1] : []
          content {
            name    = "agent-container"
            image   = var.skywalking_agent_image
            command = ["/bin/sh"]
            args    = ["-c", "cp -R /skywalking/agent /agent/"]

            volume_mount {
              name       = "skywalking-agent"
              mount_path = "/agent"
            }
          }
        }

        container {
          name              = "ts-notification-service"
          image             = "${var.image_registry}/ts-notification-service:${var.image_tags["ts-notification-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 17853
          }

          env {
            name = "NODE_IP"
            value_from {
              field_ref {
                field_path = "status.hostIP"
              }
            }
          }

          dynamic "env" {
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-notification-service" }) : {}
            content {
              name  = env.key
              value = env.value
            }
          }

          dynamic "volume_mount" {
            for_each = local.skywalking ? [1] : []
            content {
              name       = "skywalking-agent"
              mount_path = "/skywalking"
            }
          }

          env_from {
            secret_ref {
              name = kubernetes_secret.service_mysql["notification"].metadata[0].name
            }
          }

          env_from {
            config_map_ref {
              name = local.nacos_config_map
            }
          }

          resources {
            requests = local.service_requests
            limits   = local.service_limits
          }

          readiness_probe {
            tcp_socket {
              port = 17853
            }
            initial_delay_seconds = 60
            period_seconds        = 10
            timeout_seconds       = 5
          }
        }
      }
    }
  }

  depends_on = [helm_release.nacos, helm_release.rabbitmq, rabbitmq_queue.email]
}

resource "kubernetes_service" "ts_notification_service" {
  metadata {
    name      = "ts-notification-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-notification-service" })
  }

  spec {
    selector = { app = "ts-notification-service" }

    port {
      name = "http"
      port = 17853
    }
  }
}

# Python (Flask); upstream sw_deploy.yaml.sample attaches no tracing agent.
resource "kubernetes_deployment" "ts_voucher_service" {
  metadata {
    name      = "ts-voucher-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-voucher-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-voucher-service" }
    }

    template {
      metadata {
        labels = { app = "ts-voucher-service" }
      }

      spec {
        container {
          name              = "ts-voucher-service"
          image             = "${var.image_registry}/ts-voucher-service:${var.image_tags["ts-voucher-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16101
          }

          env {
            name = "NODE_IP"
            value_from {
              field_ref {
                field_path = "status.hostIP"
              }
            }
          }

          env_from {
            secret_ref {
              name = kubernetes_secret.service_mysql["voucher"].metadata[0].name
            }
          }

          env_from {
            config_map_ref {
              name = local.nacos_config_map
            }
          }

          resources {
            requests = local.service_requests
            limits   = local.service_limits
          }

          readiness_probe {
            tcp_socket {
              port = 16101
            }
            initial_delay_seconds = 60
            period_seconds        = 10
            timeout_seconds       = 5
          }
        }
      }
    }
  }

  depends_on = [helm_release.nacos, helm_release.rabbitmq]
}

resource "kubernetes_service" "ts_voucher_service" {
  metadata {
    name      = "ts-voucher-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-voucher-service" })
  }

  spec {
    selector = { app = "ts-voucher-service" }

    port {
      name = "http"
      port = 16101
    }
  }
}

resource "kubernetes_deployment" "ts_consign_service" {
  metadata {
    name      = "ts-consign-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-consign-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-consign-service" }
    }

    template {
      metadata {
        labels = { app = "ts-consign-service" }
      }

      spec {
        dynamic "volume" {
          for_each = local.skywalking ? [1] : []
          content {
            name = "skywalking-agent"
            empty_dir {}
          }
        }

        dynamic "init_container" {
          for_each = local.skywalking ? [1] : []
          content {
            name    = "agent-container"
            image   = var.skywalking_agent_image
            command = ["/bin/sh"]
            args    = ["-c", "cp -R /skywalking/agent /agent/"]

            volume_mount {
              name       = "skywalking-agent"
              mount_path = "/agent"
            }
          }
        }

        container {
          name              = "ts-consign-service"
          image             = "${var.image_registry}/ts-consign-service:${var.image_tags["ts-consign-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16111
          }

          env {
            name = "NODE_IP"
            value_from {
              field_ref {
                field_path = "status.hostIP"
              }
            }
          }

          dynamic "env" {
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-consign-service" }) : {}
            content {
              name  = env.key
              value = env.value
            }
          }

          dynamic "volume_mount" {
            for_each = local.skywalking ? [1] : []
            content {
              name       = "skywalking-agent"
              mount_path = "/skywalking"
            }
          }

          env_from {
            secret_ref {
              name = kubernetes_secret.service_mysql["consign"].metadata[0].name
            }
          }

          env_from {
            config_map_ref {
              name = local.nacos_config_map
            }
          }

          resources {
            requests = local.service_requests
            limits   = local.service_limits
          }

          readiness_probe {
            tcp_socket {
              port = 16111
            }
            initial_delay_seconds = 60
            period_seconds        = 10
            timeout_seconds       = 5
          }
        }
      }
    }
  }

  depends_on = [helm_release.nacos, helm_release.rabbitmq]
}

resource "kubernetes_service" "ts_consign_service" {
  metadata {
    name      = "ts-consign-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-consign-service" })
  }

  spec {
    selector = { app = "ts-consign-service" }

    port {
      name = "http"
      port = 16111
    }
  }
}

resource "kubernetes_deployment" "ts_consign_price_service" {
  metadata {
    name      = "ts-consign-price-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-consign-price-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-consign-price-service" }
    }

    template {
      metadata {
        labels = { app = "ts-consign-price-service" }
      }

      spec {
        dynamic "volume" {
          for_each = local.skywalking ? [1] : []
          content {
            name = "skywalking-agent"
            empty_dir {}
          }
        }

        dynamic "init_container" {
          for_each = local.skywalking ? [1] : []
          content {
            name    = "agent-container"
            image   = var.skywalking_agent_image
            command = ["/bin/sh"]
            args    = ["-c", "cp -R /skywalking/agent /agent/"]

            volume_mount {
              name       = "skywalking-agent"
              mount_path = "/agent"
            }
          }
        }

        container {
          name              = "ts-consign-price-service"
          image             = "${var.image_registry}/ts-consign-price-service:${var.image_tags["ts-consign-price-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16110
          }

          env {
            name = "NODE_IP"
            value_from {
              field_ref {
                field_path = "status.hostIP"
              }
            }
          }

          dynamic "env" {
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-consign-price-service" }) : {}
            content {
              name  = env.key
              value = env.value
            }
          }

          dynamic "volume_mount" {
            for_each = local.skywalking ? [1] : []
            content {
              name       = "skywalking-agent"
              mount_path = "/skywalking"
            }
          }

          env_from {
            secret_ref {
              name = kubernetes_secret.service_mysql["consign-price"].metadata[0].name
            }
          }

          env_from {
            config_map_ref {
              name = local.nacos_config_map
            }
          }

          resources {
            requests = local.service_requests
            limits   = local.service_limits
          }

          readiness_probe {
            tcp_socket {
              port = 16110
            }
            initial_delay_seconds = 60
            period_seconds        = 10
            timeout_seconds       = 5
          }
        }
      }
    }
  }

  depends_on = [helm_release.nacos, helm_release.rabbitmq]
}

resource "kubernetes_service" "ts_consign_price_service" {
  metadata {
    name      = "ts-consign-price-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-consign-price-service" })
  }

  spec {
    selector = { app = "ts-consign-price-service" }

    port {
      name = "http"
      port = 16110
    }
  }
}
