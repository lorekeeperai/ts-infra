# train-ticket services: admin
#
# Back-office administration services. None owns a database: each one proxies
# to the domain service that does.
#
# One literal `kubernetes_deployment` + `kubernetes_service` per service, rendered from
# deployment/kubernetes-manifests/quickstart-k8s/yamls/{deploy.yaml.sample,svc.yaml} in
# the train-ticket monorepo @ 313886e9. The names are literal on purpose: a name a
# resource *provisions* is what Lorekeeper matches against the code space that IS that
# service (TD27), and it reads only a literal. The tracing agent from sw_deploy.yaml.sample
# is the same Deployment with `tracing = "skywalking"`; see locals.tf.


resource "kubernetes_deployment" "ts_admin_basic_info_service" {
  metadata {
    name      = "ts-admin-basic-info-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-basic-info-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-admin-basic-info-service" }
    }

    template {
      metadata {
        labels = { app = "ts-admin-basic-info-service" }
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
          name              = "ts-admin-basic-info-service"
          image             = "${var.image_registry}/ts-admin-basic-info-service:${var.image_tags["ts-admin-basic-info-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18767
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-admin-basic-info-service" }) : {}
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
              port = 18767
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

resource "kubernetes_service" "ts_admin_basic_info_service" {
  metadata {
    name      = "ts-admin-basic-info-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-basic-info-service" })
  }

  spec {
    selector = { app = "ts-admin-basic-info-service" }

    port {
      name = "http"
      port = 18767
    }
  }
}

resource "kubernetes_deployment" "ts_admin_order_service" {
  metadata {
    name      = "ts-admin-order-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-order-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-admin-order-service" }
    }

    template {
      metadata {
        labels = { app = "ts-admin-order-service" }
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
          name              = "ts-admin-order-service"
          image             = "${var.image_registry}/ts-admin-order-service:${var.image_tags["ts-admin-order-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16112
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-admin-order-service" }) : {}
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
              port = 16112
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

resource "kubernetes_service" "ts_admin_order_service" {
  metadata {
    name      = "ts-admin-order-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-order-service" })
  }

  spec {
    selector = { app = "ts-admin-order-service" }

    port {
      name = "http"
      port = 16112
    }
  }
}

resource "kubernetes_deployment" "ts_admin_route_service" {
  metadata {
    name      = "ts-admin-route-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-route-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-admin-route-service" }
    }

    template {
      metadata {
        labels = { app = "ts-admin-route-service" }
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
          name              = "ts-admin-route-service"
          image             = "${var.image_registry}/ts-admin-route-service:${var.image_tags["ts-admin-route-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16113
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-admin-route-service" }) : {}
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
              port = 16113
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

resource "kubernetes_service" "ts_admin_route_service" {
  metadata {
    name      = "ts-admin-route-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-route-service" })
  }

  spec {
    selector = { app = "ts-admin-route-service" }

    port {
      name = "http"
      port = 16113
    }
  }
}

resource "kubernetes_deployment" "ts_admin_travel_service" {
  metadata {
    name      = "ts-admin-travel-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-travel-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-admin-travel-service" }
    }

    template {
      metadata {
        labels = { app = "ts-admin-travel-service" }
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
          name              = "ts-admin-travel-service"
          image             = "${var.image_registry}/ts-admin-travel-service:${var.image_tags["ts-admin-travel-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16114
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-admin-travel-service" }) : {}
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
              port = 16114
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

resource "kubernetes_service" "ts_admin_travel_service" {
  metadata {
    name      = "ts-admin-travel-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-travel-service" })
  }

  spec {
    selector = { app = "ts-admin-travel-service" }

    port {
      name = "http"
      port = 16114
    }
  }
}

resource "kubernetes_deployment" "ts_admin_user_service" {
  metadata {
    name      = "ts-admin-user-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-user-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-admin-user-service" }
    }

    template {
      metadata {
        labels = { app = "ts-admin-user-service" }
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
          name              = "ts-admin-user-service"
          image             = "${var.image_registry}/ts-admin-user-service:${var.image_tags["ts-admin-user-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16115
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-admin-user-service" }) : {}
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
              port = 16115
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

resource "kubernetes_service" "ts_admin_user_service" {
  metadata {
    name      = "ts-admin-user-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-admin-user-service" })
  }

  spec {
    selector = { app = "ts-admin-user-service" }

    port {
      name = "http"
      port = 16115
    }
  }
}
