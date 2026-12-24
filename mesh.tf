# k8s-with-istio/trainticket-gateway.yaml: an Istio Gateway on the default ingress
# controller and one VirtualService routing every UI path and /api/v1/<service> prefix
# to the Service that owns it. Kept as the upstream YAML under files/ and decoded, so
# the 40-way route table stays byte-identical to the manifest it came from (two of its
# destinations, ts-ticketinfo-service and kafka, name services this commit no longer
# builds - upstream drift, reproduced rather than repaired).
resource "kubernetes_manifest" "trainticket_gateway" {
  count = var.with_istio ? 1 : 0

  manifest = merge(
    yamldecode(file("${path.module}/files/istio/trainticket-gateway.yaml")),
    { metadata = { name = "trainticket-gateway", namespace = kubernetes_namespace.train_ticket.metadata[0].name } },
  )
}

resource "kubernetes_manifest" "trainticket_virtual_service" {
  count = var.with_istio ? 1 : 0

  manifest = merge(
    yamldecode(file("${path.module}/files/istio/trainticket-virtualservice.yaml")),
    { metadata = { name = "trainticket", namespace = kubernetes_namespace.train_ticket.metadata[0].name } },
  )

  depends_on = [kubernetes_manifest.trainticket_gateway, kubernetes_service.ts_ui_dashboard]
}

# deployment/fault-inject-deployment: a second voucher-service revision (image f1.1, a
# SQL fault) behind a DestinationRule/VirtualService that splits traffic v1:v2. The
# experiment upstream uses to demonstrate fault localisation.
resource "kubernetes_deployment" "ts_voucher_service_v2" {
  count = var.with_fault_injection ? 1 : 0

  metadata {
    name      = "ts-voucher-service-v2"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = merge(local.labels, { app = "ts-voucher-service", version = "v2" })
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "ts-voucher-service", version = "v2" }
    }

    template {
      metadata {
        # `app` must stay ts-voucher-service: the Service selector and the
        # DestinationRule subsets key on it.
        labels = { app = "ts-voucher-service", version = "v2" }
      }

      spec {
        container {
          name              = "ts-voucher-service-v2"
          image             = "kylinxiang/ts-voucher-service:f1.1"
          image_pull_policy = "Always"

          port {
            container_port = 16101
          }
        }
      }
    }
  }

  depends_on = [kubernetes_deployment.ts_voucher_service]
}

resource "kubernetes_manifest" "ts_voucher_service_destination_rule" {
  count = var.with_fault_injection ? 1 : 0

  manifest = {
    apiVersion = "networking.istio.io/v1alpha3"
    kind       = "DestinationRule"
    metadata = {
      name      = "ts-voucher-service"
      namespace = kubernetes_namespace.train_ticket.metadata[0].name
    }
    spec = {
      host = kubernetes_service.ts_voucher_service.metadata[0].name
      subsets = [
        { name = "v1", labels = { version = "v1" } },
        { name = "v2", labels = { version = "v2" } },
      ]
    }
  }
}

resource "kubernetes_manifest" "ts_voucher_service_virtual_service" {
  count = var.with_fault_injection ? 1 : 0

  manifest = {
    apiVersion = "networking.istio.io/v1alpha3"
    kind       = "VirtualService"
    metadata = {
      name      = "ts-voucher-service"
      namespace = kubernetes_namespace.train_ticket.metadata[0].name
    }
    spec = {
      hosts = [kubernetes_service.ts_voucher_service.metadata[0].name]
      http = [
        { route = [{ destination = { host = "ts-voucher-service", subset = "v1" }, weight = 10 }] },
        { route = [{ destination = { host = "ts-voucher-service", subset = "v2" }, weight = 10 }] },
      ]
    }
  }

  depends_on = [kubernetes_manifest.ts_voucher_service_destination_rule]
}
