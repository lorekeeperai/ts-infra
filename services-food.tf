# train-ticket services: food
#
# Catering: menus, station and on-train food, delivery.
#
# One literal `kubernetes_deployment` + `kubernetes_service` per service, rendered from
# deployment/kubernetes-manifests/quickstart-k8s/yamls/{deploy.yaml.sample,svc.yaml} in
# the train-ticket monorepo @ 313886e9. The names are literal on purpose: a name a
# resource *provisions* is what Lorekeeper matches against the code space that IS that
# service (TD27), and it reads only a literal. The tracing agent from sw_deploy.yaml.sample
# is the same Deployment with `tracing = "skywalking"`; see locals.tf.


# Publishes delivery orders to rabbitmq_queue.food_delivery.
resource "kubernetes_deployment" "ts_food_service" {
  metadata {
    name      = "ts-food-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-food-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-food-service" }
    }

    template {
      metadata {
        labels = { app = "ts-food-service" }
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
          name              = "ts-food-service"
          image             = "${var.image_registry}/ts-food-service:${var.image_tags["ts-food-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18856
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-food-service" }) : {}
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
              name = kubernetes_secret.service_mysql["food"].metadata[0].name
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
              port = 18856
            }
            initial_delay_seconds = 60
            period_seconds        = 10
            timeout_seconds       = 5
          }
        }
      }
    }
  }

  depends_on = [helm_release.nacos, helm_release.rabbitmq, rabbitmq_queue.food_delivery]
}

resource "kubernetes_service" "ts_food_service" {
  metadata {
    name      = "ts-food-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-food-service" })
  }

  spec {
    selector = { app = "ts-food-service" }

    port {
      name = "http"
      port = 18856
    }
  }
}

# Upstream svc.yaml has no Service for this Deployment; one is declared here so
# the name the code addresses resolves in-cluster.
resource "kubernetes_deployment" "ts_food_delivery_service" {
  metadata {
    name      = "ts-food-delivery-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-food-delivery-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-food-delivery-service" }
    }

    template {
      metadata {
        labels = { app = "ts-food-delivery-service" }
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
          name              = "ts-food-delivery-service"
          image             = "${var.image_registry}/ts-food-delivery-service:${var.image_tags["ts-food-delivery-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18957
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-food-delivery-service" }) : {}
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
              name = kubernetes_secret.service_mysql["food-delivery"].metadata[0].name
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
              port = 18957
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

resource "kubernetes_service" "ts_food_delivery_service" {
  metadata {
    name      = "ts-food-delivery-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-food-delivery-service" })
  }

  spec {
    selector = { app = "ts-food-delivery-service" }

    port {
      name = "http"
      port = 18957
    }
  }
}

resource "kubernetes_deployment" "ts_station_food_service" {
  metadata {
    name      = "ts-station-food-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-station-food-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-station-food-service" }
    }

    template {
      metadata {
        labels = { app = "ts-station-food-service" }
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
          name              = "ts-station-food-service"
          image             = "${var.image_registry}/ts-station-food-service:${var.image_tags["ts-station-food-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18855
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-station-food-service" }) : {}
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
              name = kubernetes_secret.service_mysql["station-food"].metadata[0].name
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
              port = 18855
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

resource "kubernetes_service" "ts_station_food_service" {
  metadata {
    name      = "ts-station-food-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-station-food-service" })
  }

  spec {
    selector = { app = "ts-station-food-service" }

    port {
      name = "http"
      port = 18855
    }
  }
}

resource "kubernetes_deployment" "ts_train_food_service" {
  metadata {
    name      = "ts-train-food-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-train-food-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-train-food-service" }
    }

    template {
      metadata {
        labels = { app = "ts-train-food-service" }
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
          name              = "ts-train-food-service"
          image             = "${var.image_registry}/ts-train-food-service:${var.image_tags["ts-train-food-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 19999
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-train-food-service" }) : {}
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
              name = kubernetes_secret.service_mysql["train-food"].metadata[0].name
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
              port = 19999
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

resource "kubernetes_service" "ts_train_food_service" {
  metadata {
    name      = "ts-train-food-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-train-food-service" })
  }

  spec {
    selector = { app = "ts-train-food-service" }

    port {
      name = "http"
      port = 19999
    }
  }
}

# Consumes rabbitmq_queue.food_delivery.
resource "kubernetes_deployment" "ts_delivery_service" {
  metadata {
    name      = "ts-delivery-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-delivery-service" })
  }

  spec {
    replicas = var.replicas

    selector {
      match_labels = { app = "ts-delivery-service" }
    }

    template {
      metadata {
        labels = { app = "ts-delivery-service" }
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
          name              = "ts-delivery-service"
          image             = "${var.image_registry}/ts-delivery-service:${var.image_tags["ts-delivery-service"]}"
          image_pull_policy = "IfNotPresent"

          port {
            container_port = 18808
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
            for_each = local.skywalking ? merge(local.skywalking_env, { SW_AGENT_NAME = "ts-delivery-service" }) : {}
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
              name = kubernetes_secret.service_mysql["delivery"].metadata[0].name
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
              port = 18808
            }
            initial_delay_seconds = 60
            period_seconds        = 10
            timeout_seconds       = 5
          }
        }
      }
    }
  }

  depends_on = [helm_release.nacos, helm_release.rabbitmq, rabbitmq_queue.food_delivery]
}

resource "kubernetes_service" "ts_delivery_service" {
  metadata {
    name      = "ts-delivery-service"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-delivery-service" })
  }

  spec {
    selector = { app = "ts-delivery-service" }

    port {
      name = "http"
      port = 18808
    }
  }
}
