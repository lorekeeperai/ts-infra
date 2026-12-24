resource "kubernetes_namespace" "train_ticket" {
  metadata {
    name   = var.namespace
    labels = local.labels
  }
}
