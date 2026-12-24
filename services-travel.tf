# train-ticket services: travel
#
# Timetable, routing, stations, trains and pricing.
#
# One literal `kubernetes_deployment` + `kubernetes_service` per service, rendered from
# deployment/kubernetes-manifests/quickstart-k8s/yamls/{deploy.yaml.sample,svc.yaml} in
# the train-ticket monorepo @ 313886e9. The names are literal on purpose: a name a
# resource *provisions* is what Lorekeeper matches against the code space that IS that
# service (TD27), and it reads only a literal. The tracing agent from sw_deploy.yaml.sample
# is the same Deployment with `tracing = "skywalking"`; see locals.tf.


resource "kubernetes_deployment" "ts_travel_service" {
  metadata {
    name      = "ts-travel-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-travel-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-travel-service" }
    }

    template {
      metadata {
        labels = { app = "ts-travel-service" }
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
          name              = "ts-travel-service"
          image             = "${var.image_registry}/ts-travel-service:${var.image_tags["ts-travel-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 12346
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-travel-service" }) : {}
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
              name = kubernetes_secret.service_mysql["travel"].metadata[0].name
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
              port = 12346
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

resource "kubernetes_service" "ts_travel_service" {
  metadata {
    name      = "ts-travel-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-travel-service" })
  }

  spec {
    selector = { app = "ts-travel-service" }

    port {
      name = "http"
      port = 12346
    }
  }
}

resource "kubernetes_deployment" "ts_travel2_service" {
  metadata {
    name      = "ts-travel2-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-travel2-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-travel2-service" }
    }

    template {
      metadata {
        labels = { app = "ts-travel2-service" }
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
          name              = "ts-travel2-service"
          image             = "${var.image_registry}/ts-travel2-service:${var.image_tags["ts-travel2-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16346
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-travel2-service" }) : {}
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
              name = kubernetes_secret.service_mysql["travel2"].metadata[0].name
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
              port = 16346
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

resource "kubernetes_service" "ts_travel2_service" {
  metadata {
    name      = "ts-travel2-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-travel2-service" })
  }

  spec {
    selector = { app = "ts-travel2-service" }

    port {
      name = "http"
      port = 16346
    }
  }
}

resource "kubernetes_deployment" "ts_travel_plan_service" {
  metadata {
    name      = "ts-travel-plan-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-travel-plan-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-travel-plan-service" }
    }

    template {
      metadata {
        labels = { app = "ts-travel-plan-service" }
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
          name              = "ts-travel-plan-service"
          image             = "${var.image_registry}/ts-travel-plan-service:${var.image_tags["ts-travel-plan-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 14322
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-travel-plan-service" }) : {}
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
              port = 14322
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

resource "kubernetes_service" "ts_travel_plan_service" {
  metadata {
    name      = "ts-travel-plan-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-travel-plan-service" })
  }

  spec {
    selector = { app = "ts-travel-plan-service" }

    port {
      name = "http"
      port = 14322
    }
  }
}

resource "kubernetes_deployment" "ts_route_service" {
  metadata {
    name      = "ts-route-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-route-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-route-service" }
    }

    template {
      metadata {
        labels = { app = "ts-route-service" }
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
          name              = "ts-route-service"
          image             = "${var.image_registry}/ts-route-service:${var.image_tags["ts-route-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 11178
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-route-service" }) : {}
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
              name = kubernetes_secret.service_mysql["route"].metadata[0].name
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
              port = 11178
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

resource "kubernetes_service" "ts_route_service" {
  metadata {
    name      = "ts-route-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-route-service" })
  }

  spec {
    selector = { app = "ts-route-service" }

    port {
      name = "http"
      port = 11178
    }
  }
}

resource "kubernetes_deployment" "ts_route_plan_service" {
  metadata {
    name      = "ts-route-plan-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-route-plan-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-route-plan-service" }
    }

    template {
      metadata {
        labels = { app = "ts-route-plan-service" }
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
          name              = "ts-route-plan-service"
          image             = "${var.image_registry}/ts-route-plan-service:${var.image_tags["ts-route-plan-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 14578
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-route-plan-service" }) : {}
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
              port = 14578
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

resource "kubernetes_service" "ts_route_plan_service" {
  metadata {
    name      = "ts-route-plan-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-route-plan-service" })
  }

  spec {
    selector = { app = "ts-route-plan-service" }

    port {
      name = "http"
      port = 14578
    }
  }
}

resource "kubernetes_deployment" "ts_station_service" {
  metadata {
    name      = "ts-station-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-station-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-station-service" }
    }

    template {
      metadata {
        labels = { app = "ts-station-service" }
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
          name              = "ts-station-service"
          image             = "${var.image_registry}/ts-station-service:${var.image_tags["ts-station-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 12345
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-station-service" }) : {}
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
              name = kubernetes_secret.service_mysql["station"].metadata[0].name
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
              port = 12345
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

resource "kubernetes_service" "ts_station_service" {
  metadata {
    name      = "ts-station-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-station-service" })
  }

  spec {
    selector = { app = "ts-station-service" }

    port {
      name = "http"
      port = 12345
    }
  }
}

resource "kubernetes_deployment" "ts_train_service" {
  metadata {
    name      = "ts-train-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-train-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-train-service" }
    }

    template {
      metadata {
        labels = { app = "ts-train-service" }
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
          name              = "ts-train-service"
          image             = "${var.image_registry}/ts-train-service:${var.image_tags["ts-train-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 14567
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-train-service" }) : {}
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
              name = kubernetes_secret.service_mysql["train"].metadata[0].name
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
              port = 14567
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

resource "kubernetes_service" "ts_train_service" {
  metadata {
    name      = "ts-train-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-train-service" })
  }

  spec {
    selector = { app = "ts-train-service" }

    port {
      name = "http"
      port = 14567
    }
  }
}

resource "kubernetes_deployment" "ts_config_service" {
  metadata {
    name      = "ts-config-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-config-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-config-service" }
    }

    template {
      metadata {
        labels = { app = "ts-config-service" }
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
          name              = "ts-config-service"
          image             = "${var.image_registry}/ts-config-service:${var.image_tags["ts-config-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 15679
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-config-service" }) : {}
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
              name = kubernetes_secret.service_mysql["config"].metadata[0].name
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
              port = 15679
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

resource "kubernetes_service" "ts_config_service" {
  metadata {
    name      = "ts-config-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-config-service" })
  }

  spec {
    selector = { app = "ts-config-service" }

    port {
      name = "http"
      port = 15679
    }
  }
}

resource "kubernetes_deployment" "ts_price_service" {
  metadata {
    name      = "ts-price-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-price-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-price-service" }
    }

    template {
      metadata {
        labels = { app = "ts-price-service" }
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
          name              = "ts-price-service"
          image             = "${var.image_registry}/ts-price-service:${var.image_tags["ts-price-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 16579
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-price-service" }) : {}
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
              name = kubernetes_secret.service_mysql["price"].metadata[0].name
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
              port = 16579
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

resource "kubernetes_service" "ts_price_service" {
  metadata {
    name      = "ts-price-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-price-service" })
  }

  spec {
    selector = { app = "ts-price-service" }

    port {
      name = "http"
      port = 16579
    }
  }
}

resource "kubernetes_deployment" "ts_basic_service" {
  metadata {
    name      = "ts-basic-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-basic-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-basic-service" }
    }

    template {
      metadata {
        labels = { app = "ts-basic-service" }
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
          name              = "ts-basic-service"
          image             = "${var.image_registry}/ts-basic-service:${var.image_tags["ts-basic-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 15680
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-basic-service" }) : {}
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
              port = 15680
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

resource "kubernetes_service" "ts_basic_service" {
  metadata {
    name      = "ts-basic-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-basic-service" })
  }

  spec {
    selector = { app = "ts-basic-service" }

    port {
      name = "http"
      port = 15680
    }
  }
}

resource "kubernetes_deployment" "ts_seat_service" {
  metadata {
    name      = "ts-seat-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-seat-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-seat-service" }
    }

    template {
      metadata {
        labels = { app = "ts-seat-service" }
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
          name              = "ts-seat-service"
          image             = "${var.image_registry}/ts-seat-service:${var.image_tags["ts-seat-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18898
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-seat-service" }) : {}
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
              port = 18898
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

resource "kubernetes_service" "ts_seat_service" {
  metadata {
    name      = "ts-seat-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-seat-service" })
  }

  spec {
    selector = { app = "ts-seat-service" }

    port {
      name = "http"
      port = 18898
    }
  }
}
