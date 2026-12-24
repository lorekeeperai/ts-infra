# The optional stacks deploy.sh applies with kubectl: --with-monitoring (prometheus/),
# --with-tracing (skywalking/), plus the two the monorepo ships without a flag
# (efk-deployment/, k8s-with-jaeger/). Each is a local module so the root reads as the
# estate and the module as the manifest directory it renders.

module "prometheus" {
  count  = var.with_monitoring ? 1 : 0
  source = "./modules/prometheus"

  # Upstream pins these to kube-system; kept, so the manifests round-trip.
  namespace = "kube-system"
}

module "skywalking" {
  count  = var.tracing == "skywalking" ? 1 : 0
  source = "./modules/skywalking"

  namespace = kubernetes_namespace.train_ticket.metadata[0].name
}

module "jaeger" {
  count  = var.tracing == "jaeger" ? 1 : 0
  source = "./modules/jaeger"

  namespace = kubernetes_namespace.train_ticket.metadata[0].name
}

module "efk" {
  count  = var.with_logging ? 1 : 0
  source = "./modules/efk"

  namespace = "kube-system"
}
