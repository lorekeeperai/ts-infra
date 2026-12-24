provider "kubernetes" {
  config_path    = var.kubeconfig
  config_context = var.kube_context
}

provider "helm" {
  kubernetes {
    config_path    = var.kubeconfig
    config_context = var.kube_context
  }
}

# The queues are declared against the broker the `rabbitmq` release runs, over its
# management API. The chart image (codewisdom/rabbitmq:3) ships the management plugin
# on 15672; reach it through a port-forward or the endpoint variable.
provider "rabbitmq" {
  endpoint = var.rabbitmq_management_endpoint
  username = var.rabbitmq_username
  password = var.rabbitmq_password
}
