# deployment/kubernetes-manifests/skywalking: Elasticsearch 7 single node, the SkyWalking
# OAP server storing into it, and the UI. The service Deployments in the root reach the
# OAP by the Service name `skywalking` on 11800 (locals.skywalking_env).

terraform {
  required_providers {
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

resource "kubernetes_deployment" "elasticsearch" {
  metadata {
    name      = "elasticsearch"
    namespace = var.namespace
    labels    = { app = "elasticsearch" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "elasticsearch" }
    }

    template {
      metadata {
        labels = { app = "elasticsearch" }
      }

      spec {
        container {
          name  = "elasticsearch"
          image = "docker.elastic.co/elasticsearch/elasticsearch:7.1.0"

          env {
            name  = "discovery.type"
            value = "single-node"
          }

          port {
            name           = "db"
            container_port = 9200
            protocol       = "TCP"
          }
          port {
            # sic: the upstream manifest misspells the port name
            name           = "tramsport"
            container_port = 9300
            protocol       = "TCP"
          }

          resources {
            requests = { cpu = "500m", memory = "2Gi" }
            limits   = { cpu = "500m", memory = "2Gi" }
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "elasticsearch" {
  metadata {
    name      = "elasticsearch"
    namespace = var.namespace
    labels    = { app = "elasticsearch" }
  }

  spec {
    selector = { app = "elasticsearch" }

    port {
      name        = "db"
      port        = 9200
      target_port = 9200
    }
    port {
      name        = "transport"
      port        = 9300
      target_port = 9300
    }
  }
}

resource "kubernetes_config_map" "skywalking" {
  metadata {
    name      = "skywalking-cm"
    namespace = var.namespace
  }

  data = {
    STORAGE                  = "elasticsearch"
    STORAGE_ES_CLUSTER_NODES = "${kubernetes_service.elasticsearch.metadata[0].name}:9200"
    CORE_GRPC_PORT           = "11800"
    CORE_REST_PORT           = "12800"
  }
}

resource "kubernetes_deployment" "skywalking" {
  metadata {
    name      = "skywalking"
    namespace = var.namespace
    labels    = { app = "skywalking" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "skywalking" }
    }

    template {
      metadata {
        labels = { app = "skywalking" }
      }

      spec {
        container {
          name  = "skywalking"
          image = "apache/skywalking-oap-server:8.5.0-es7"

          env_from {
            config_map_ref {
              name = kubernetes_config_map.skywalking.metadata[0].name
            }
          }

          port {
            name           = "rest"
            container_port = 12800
          }
          port {
            name           = "grpc"
            container_port = 11800
          }

          volume_mount {
            name       = "volume-localtime"
            mount_path = "/etc/localtime"
          }
        }

        volume {
          name = "volume-localtime"
          host_path {
            path = "/etc/localtime"
          }
        }
      }
    }
  }

  depends_on = [kubernetes_deployment.elasticsearch]
}

resource "kubernetes_service" "skywalking" {
  metadata {
    name      = "skywalking"
    namespace = var.namespace
    labels    = { app = "skywalking" }
  }

  spec {
    type     = "ClusterIP"
    selector = { app = "skywalking" }

    port {
      name        = "rest"
      port        = 12800
      target_port = 12800
    }
    port {
      name        = "grpc"
      port        = 11800
      target_port = 11800
    }
  }
}

resource "kubernetes_deployment" "skywalking_ui" {
  metadata {
    name      = "skywalking-ui"
    namespace = var.namespace
    labels    = { app = "skywalking-ui" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "skywalking-ui" }
    }

    template {
      metadata {
        labels = { app = "skywalking-ui" }
      }

      spec {
        container {
          name  = "skywalking-ui"
          image = "apache/skywalking-ui:8.5.0"

          env {
            name  = "SW_OAP_ADDRESS"
            value = "${kubernetes_service.skywalking.metadata[0].name}:12800"
          }

          port {
            container_port = 8080
          }

          volume_mount {
            name       = "volume-localtime"
            mount_path = "/etc/localtime"
          }
        }

        volume {
          name = "volume-localtime"
          host_path {
            path = "/etc/localtime"
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "skywalking_ui" {
  metadata {
    name      = "skywalking-ui"
    namespace = var.namespace
    labels    = { app = "skywalking-ui" }
  }

  spec {
    type     = "NodePort"
    selector = { app = "skywalking-ui" }

    port {
      port        = 8080
      target_port = 8080
      node_port   = 30005
    }
  }
}
