# Step <1/3> of hack/deploy/utils.sh: the platform the services register with and talk
# through. Three Helm releases from the charts vendored in the monorepo.

# MySQL for Nacos itself (release "nacosdb"; RadonDB chart, 3 replicas).
resource "helm_release" "nacosdb" {
  name      = "nacosdb"
  chart     = "${path.module}/charts/mysql"
  namespace = kubernetes_namespace.train_ticket.metadata[0].name

  set {
    name  = "mysql.mysqlUser"
    value = var.nacos_db_user
  }
  set_sensitive {
    name  = "mysql.mysqlPassword"
    value = var.nacos_db_password
  }
  set_sensitive {
    name  = "mysql.mysqlReplicationPassword"
    value = var.mysql_replication_password
  }
  set {
    name  = "mysql.mysqlDatabase"
    value = var.nacos_db_name
  }
}

# Nacos: service registry and config server. Every service's spring.cloud.nacos.discovery
# points at the headless service this release creates, through the ConfigMap it also
# creates (NACOS_ADDRS); see locals.nacos_config_map.
resource "helm_release" "nacos" {
  name      = "nacos"
  chart     = "${path.module}/charts/nacos"
  namespace = kubernetes_namespace.train_ticket.metadata[0].name

  set {
    name  = "nacos.db.host"
    value = "${helm_release.nacosdb.name}-mysql-leader"
  }
  set {
    name  = "nacos.db.username"
    value = var.nacos_db_user
  }
  set {
    name  = "nacos.db.name"
    value = var.nacos_db_name
  }
  set_sensitive {
    name  = "nacos.db.password"
    value = var.nacos_db_password
  }

  depends_on = [helm_release.nacosdb]
}

# RabbitMQ: the broker behind the two queues in messaging.tf. The chart also writes a
# ConfigMap named after the release carrying `rabbitmq_host`, which spring.rabbitmq.host
# resolves through.
resource "helm_release" "rabbitmq" {
  name      = "rabbitmq"
  chart     = "${path.module}/charts/rabbitmq"
  namespace = kubernetes_namespace.train_ticket.metadata[0].name
}
