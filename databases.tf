# Step <2/3> of hack/deploy/utils.sh: MySQL for the services.
#
# Upstream renders these with a shell loop over svc_list, so they are `for_each` here:
# the release and Secret names are computed, not literal, exactly as the loop computes
# them. (A `kubernetes_deployment` name in services-*.tf is literal because upstream wrote
# each one by hand.)

# Quick start: one shared cluster, release "tsdb".
resource "helm_release" "tsdb" {
  count = var.independent_db ? 0 : 1

  name      = "tsdb"
  chart     = "${path.module}/charts/mysql"
  namespace = kubernetes_namespace.train_ticket.metadata[0].name

  set {
    name  = "mysql.mysqlUser"
    value = var.mysql_user
  }
  set_sensitive {
    name  = "mysql.mysqlPassword"
    value = var.mysql_password
  }
  set_sensitive {
    name  = "mysql.mysqlReplicationPassword"
    value = var.mysql_replication_password
  }
  set {
    name  = "mysql.mysqlDatabase"
    value = var.mysql_database
  }
}

# --independent-db: one cluster per database-backed service, release "ts-<name>".
resource "helm_release" "service_mysql" {
  for_each = var.independent_db ? toset(local.database_services) : toset([])

  name      = "ts-${each.key}"
  chart     = "${path.module}/charts/mysql"
  namespace = kubernetes_namespace.train_ticket.metadata[0].name

  set {
    name  = "mysql.mysqlUser"
    value = var.mysql_user
  }
  set_sensitive {
    name  = "mysql.mysqlPassword"
    value = var.mysql_password
  }
  set_sensitive {
    name  = "mysql.mysqlReplicationPassword"
    value = var.mysql_replication_password
  }
  set {
    name  = "mysql.mysqlDatabase"
    value = var.mysql_database
  }
}

# gen-mysql-secret.sh: a Secret ts-<name>-mysql per service, keys <NAME>_MYSQL_{HOST,
# PORT,DATABASE,USER,PASSWORD}, consumed by that service's Deployment through envFrom.
resource "kubernetes_secret" "service_mysql" {
  for_each = toset(local.database_services)

  metadata {
    name      = "ts-${each.key}-mysql"
    namespace = kubernetes_namespace.train_ticket.metadata[0].name
    labels    = local.labels
  }

  data = {
    "${upper(replace(each.key, "-", "_"))}_MYSQL_HOST"     = local.mysql_host[each.key]
    "${upper(replace(each.key, "-", "_"))}_MYSQL_PORT"     = "3306"
    "${upper(replace(each.key, "-", "_"))}_MYSQL_DATABASE" = var.mysql_database
    "${upper(replace(each.key, "-", "_"))}_MYSQL_USER"     = var.mysql_user
    "${upper(replace(each.key, "-", "_"))}_MYSQL_PASSWORD" = var.mysql_password
  }

  depends_on = [helm_release.tsdb, helm_release.service_mysql]
}
