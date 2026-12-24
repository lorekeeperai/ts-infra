# train-ticket services: order
#
# Booking, orders, payment and the order lifecycle.
#
# One literal `kubernetes_deployment` + `kubernetes_service` per service, rendered from
# deployment/kubernetes-manifests/quickstart-k8s/yamls/{deploy.yaml.sample,svc.yaml} in
# the train-ticket monorepo @ 313886e9. The names are literal on purpose: a name a
# resource *provisions* is what Lorekeeper matches against the code space that IS that
# service (TD27), and it reads only a literal. The tracing agent from sw_deploy.yaml.sample
# is the same Deployment with `tracing = "skywalking"`; see locals.tf.


resource "kubernetes_deployment" "ts_order_service" {
  metadata {
    name      = "ts-order-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-order-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-order-service" }
    }

    template {
      metadata {
        labels = { app = "ts-order-service" }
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
          name              = "ts-order-service"
          image             = "${var.image_registry}/ts-order-service:${var.image_tags["ts-order-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 12031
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-order-service" }) : {}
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
              name = kubernetes_secret.service_mysql["order"].metadata[0].name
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
              port = 12031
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

resource "kubernetes_service" "ts_order_service" {
  metadata {
    name      = "ts-order-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-order-service" })
  }

  spec {
    selector = { app = "ts-order-service" }

    port {
      name = "http"
      port = 12031
    }
  }
}

resource "kubernetes_deployment" "ts_order_other_service" {
  metadata {
    name      = "ts-order-other-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-order-other-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-order-other-service" }
    }

    template {
      metadata {
        labels = { app = "ts-order-other-service" }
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
          name              = "ts-order-other-service"
          image             = "${var.image_registry}/ts-order-other-service:${var.image_tags["ts-order-other-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 12032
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-order-other-service" }) : {}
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
              name = kubernetes_secret.service_mysql["order-other"].metadata[0].name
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
              port = 12032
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

resource "kubernetes_service" "ts_order_other_service" {
  metadata {
    name      = "ts-order-other-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-order-other-service" })
  }

  spec {
    selector = { app = "ts-order-other-service" }

    port {
      name = "http"
      port = 12032
    }
  }
}

# Publishes booking notifications to rabbitmq_queue.email.
resource "kubernetes_deployment" "ts_preserve_service" {
  metadata {
    name      = "ts-preserve-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-preserve-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-preserve-service" }
    }

    template {
      metadata {
        labels = { app = "ts-preserve-service" }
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
          name              = "ts-preserve-service"
          image             = "${var.image_registry}/ts-preserve-service:${var.image_tags["ts-preserve-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 14568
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-preserve-service" }) : {}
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
              port = 14568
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

resource "kubernetes_service" "ts_preserve_service" {
  metadata {
    name      = "ts-preserve-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-preserve-service" })
  }

  spec {
    selector = { app = "ts-preserve-service" }

    port {
      name = "http"
      port = 14568
    }
  }
}

# Publishes booking notifications to rabbitmq_queue.email.
resource "kubernetes_deployment" "ts_preserve_other_service" {
  metadata {
    name      = "ts-preserve-other-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-preserve-other-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-preserve-other-service" }
    }

    template {
      metadata {
        labels = { app = "ts-preserve-other-service" }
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
          name              = "ts-preserve-other-service"
          image             = "${var.image_registry}/ts-preserve-other-service:${var.image_tags["ts-preserve-other-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 14569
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-preserve-other-service" }) : {}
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
              port = 14569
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

resource "kubernetes_service" "ts_preserve_other_service" {
  metadata {
    name      = "ts-preserve-other-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-preserve-other-service" })
  }

  spec {
    selector = { app = "ts-preserve-other-service" }

    port {
      name = "http"
      port = 14569
    }
  }
}

resource "kubernetes_deployment" "ts_cancel_service" {
  metadata {
    name      = "ts-cancel-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-cancel-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-cancel-service" }
    }

    template {
      metadata {
        labels = { app = "ts-cancel-service" }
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
          name              = "ts-cancel-service"
          image             = "${var.image_registry}/ts-cancel-service:${var.image_tags["ts-cancel-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18885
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-cancel-service" }) : {}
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
              port = 18885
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

resource "kubernetes_service" "ts_cancel_service" {
  metadata {
    name      = "ts-cancel-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-cancel-service" })
  }

  spec {
    selector = { app = "ts-cancel-service" }

    port {
      name = "http"
      port = 18885
    }
  }
}

resource "kubernetes_deployment" "ts_rebook_service" {
  metadata {
    name      = "ts-rebook-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-rebook-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-rebook-service" }
    }

    template {
      metadata {
        labels = { app = "ts-rebook-service" }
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
          name              = "ts-rebook-service"
          image             = "${var.image_registry}/ts-rebook-service:${var.image_tags["ts-rebook-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18886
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-rebook-service" }) : {}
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
              port = 18886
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

resource "kubernetes_service" "ts_rebook_service" {
  metadata {
    name      = "ts-rebook-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-rebook-service" })
  }

  spec {
    selector = { app = "ts-rebook-service" }

    port {
      name = "http"
      port = 18886
    }
  }
}

resource "kubernetes_deployment" "ts_execute_service" {
  metadata {
    name      = "ts-execute-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-execute-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-execute-service" }
    }

    template {
      metadata {
        labels = { app = "ts-execute-service" }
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
          name              = "ts-execute-service"
          image             = "${var.image_registry}/ts-execute-service:${var.image_tags["ts-execute-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 12386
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-execute-service" }) : {}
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
              port = 12386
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

resource "kubernetes_service" "ts_execute_service" {
  metadata {
    name      = "ts-execute-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-execute-service" })
  }

  spec {
    selector = { app = "ts-execute-service" }

    port {
      name = "http"
      port = 12386
    }
  }
}

resource "kubernetes_deployment" "ts_inside_payment_service" {
  metadata {
    name      = "ts-inside-payment-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-inside-payment-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-inside-payment-service" }
    }

    template {
      metadata {
        labels = { app = "ts-inside-payment-service" }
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
          name              = "ts-inside-payment-service"
          image             = "${var.image_registry}/ts-inside-payment-service:${var.image_tags["ts-inside-payment-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18673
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-inside-payment-service" }) : {}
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
              name = kubernetes_secret.service_mysql["inside-payment"].metadata[0].name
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
              port = 18673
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

resource "kubernetes_service" "ts_inside_payment_service" {
  metadata {
    name      = "ts-inside-payment-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-inside-payment-service" })
  }

  spec {
    selector = { app = "ts-inside-payment-service" }

    port {
      name = "http"
      port = 18673
    }
  }
}

resource "kubernetes_deployment" "ts_payment_service" {
  metadata {
    name      = "ts-payment-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-payment-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-payment-service" }
    }

    template {
      metadata {
        labels = { app = "ts-payment-service" }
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
          name              = "ts-payment-service"
          image             = "${var.image_registry}/ts-payment-service:${var.image_tags["ts-payment-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 19001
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-payment-service" }) : {}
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
              name = kubernetes_secret.service_mysql["payment"].metadata[0].name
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
              port = 19001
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

resource "kubernetes_service" "ts_payment_service" {
  metadata {
    name      = "ts-payment-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-payment-service" })
  }

  spec {
    selector = { app = "ts-payment-service" }

    port {
      name = "http"
      port = 19001
    }
  }
}

resource "kubernetes_deployment" "ts_assurance_service" {
  metadata {
    name      = "ts-assurance-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-assurance-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-assurance-service" }
    }

    template {
      metadata {
        labels = { app = "ts-assurance-service" }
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
          name              = "ts-assurance-service"
          image             = "${var.image_registry}/ts-assurance-service:${var.image_tags["ts-assurance-service"]}"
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-assurance-service" }) : {}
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
              name = kubernetes_secret.service_mysql["assurance"].metadata[0].name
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

resource "kubernetes_service" "ts_assurance_service" {
  metadata {
    name      = "ts-assurance-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-assurance-service" })
  }

  spec {
    selector = { app = "ts-assurance-service" }

    port {
      name = "http"
      port = 18888
    }
  }
}

# Upstream svc.yaml has no Service for this Deployment; one is declared here so
# the name the code addresses resolves in-cluster.
resource "kubernetes_deployment" "ts_wait_order_service" {
  metadata {
    name      = "ts-wait-order-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-wait-order-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-wait-order-service" }
    }

    template {
      metadata {
        labels = { app = "ts-wait-order-service" }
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
          name              = "ts-wait-order-service"
          image             = "${var.image_registry}/ts-wait-order-service:${var.image_tags["ts-wait-order-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 17525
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-wait-order-service" }) : {}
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
              name = kubernetes_secret.service_mysql["wait-order"].metadata[0].name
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
              port = 17525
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

resource "kubernetes_service" "ts_wait_order_service" {
  metadata {
    name      = "ts-wait-order-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-wait-order-service" })
  }

  spec {
    selector = { app = "ts-wait-order-service" }

    port {
      name = "http"
      port = 17525
    }
  }
}

# Node.js (Express).
resource "kubernetes_deployment" "ts_ticket_office_service" {
  metadata {
    name      = "ts-ticket-office-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-ticket-office-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-ticket-office-service" }
    }

    template {
      metadata {
        labels = { app = "ts-ticket-office-service" }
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
          name              = "ts-ticket-office-service"
          image             = "${var.image_registry}/ts-ticket-office-service:${var.image_tags["ts-ticket-office-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16108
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-ticket-office-service" }) : {}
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
              name = kubernetes_secret.service_mysql["ticket-office"].metadata[0].name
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
              port = 16108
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

resource "kubernetes_service" "ts_ticket_office_service" {
  metadata {
    name      = "ts-ticket-office-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-ticket-office-service" })
  }

  spec {
    selector = { app = "ts-ticket-office-service" }

    port {
      name = "http"
      port = 16108
    }
  }
}

resource "kubernetes_deployment" "ts_contacts_service" {
  metadata {
    name      = "ts-contacts-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-contacts-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-contacts-service" }
    }

    template {
      metadata {
        labels = { app = "ts-contacts-service" }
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
          name              = "ts-contacts-service"
          image             = "${var.image_registry}/ts-contacts-service:${var.image_tags["ts-contacts-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 12347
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-contacts-service" }) : {}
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
              name = kubernetes_secret.service_mysql["contacts"].metadata[0].name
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
              port = 12347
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

resource "kubernetes_service" "ts_contacts_service" {
  metadata {
    name      = "ts-contacts-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-contacts-service" })
  }

  spec {
    selector = { app = "ts-contacts-service" }

    port {
      name = "http"
      port = 12347
    }
  }
}
