locals {
  labels = {
    "app.kubernetes.io/part-of"    = "train-ticket"
    "app.kubernetes.io/managed-by" = "terraform"
  }

  # The services that own a MySQL schema: `svc_list` in hack/deploy/gen-mysql-secret.sh,
  # verbatim. Each gets a Secret ts-<name>-mysql and, with independent_db, its own cluster.
  database_services = [
    "assurance", "auth", "config", "consign-price", "consign", "contacts", "delivery",
    "food", "food-delivery", "inside-payment", "notification", "order-other", "order",
    "payment", "price", "route", "security", "station-food", "station", "ticket-office",
    "train-food", "train", "travel", "travel2", "user", "voucher", "wait-order",
  ]

  # Every service reads NACOS_ADDRS from the ConfigMap the nacos chart names after its
  # release (update_tt_dp_cm seds "nacos" to the release name in the manifests).
  nacos_config_map = helm_release.nacos.name

  # The MySQL leader each service's Secret points at: its own cluster, or the shared one.
  mysql_host = {
    for s in local.database_services :
    s => var.independent_db ? "${helm_release.service_mysql[s].name}-mysql-leader" : "${one(helm_release.tsdb).name}-mysql-leader"
  }

  service_requests = { cpu = "100m", memory = "300Mi" }
  service_limits   = { cpu = "500m", memory = "2000Mi" }

  # sw_deploy.yaml.sample: the same Deployments with the agent init container and these
  # variables. SW_AGENT_NAME is the app label, set per service where the block is rendered.
  skywalking = var.tracing == "skywalking"
  skywalking_env = {
    SW_AGENT_COLLECTOR_BACKEND_SERVICES = "skywalking:11800"
    SW_GRPC_LOG_SERVER_HOST             = "skywalking"
    SW_GRPC_LOG_SERVER_PORT             = "11800"
    JAVA_TOOL_OPTIONS                   = "-javaagent:/skywalking/agent/skywalking-agent.jar"
  }
}
