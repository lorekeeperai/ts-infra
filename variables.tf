variable "kubeconfig" {
  type        = string
  description = "Path to the kubeconfig the kubernetes and helm providers use"
  default     = "~/.kube/config"
}

variable "kube_context" {
  type        = string
  description = "kubeconfig context; null takes the current one"
  default     = null
}

variable "namespace" {
  type        = string
  description = "Namespace for every train-ticket workload (make deploy Namespace=...)"
  default     = "train-ticket"
}

variable "image_registry" {
  type        = string
  description = "Registry/org the service images are pulled from (Makefile Repo=)"
  default     = "codewisdom"
}

variable "replicas" {
  type        = number
  description = "Replicas per service Deployment; upstream runs one of each"
  default     = 1
}

# --- deploy.sh flags -------------------------------------------------------------------

variable "independent_db" {
  type        = bool
  description = "--independent-db: one MySQL cluster per database-backed service instead of the shared tsdb release"
  default     = true
}

variable "with_monitoring" {
  type        = bool
  description = "--with-monitoring: Prometheus, Alertmanager, Grafana, node-exporter, kube-state-metrics, alertsnitch"
  default     = true
}

variable "tracing" {
  type        = string
  description = "--with-tracing: skywalking (agent-injected, upstream default), jaeger (the docker-compose/k8s-with-jaeger variant), or none"
  default     = "skywalking"

  validation {
    condition     = contains(["skywalking", "jaeger", "none"], var.tracing)
    error_message = "tracing must be one of skywalking, jaeger, none."
  }
}

variable "with_logging" {
  type        = bool
  description = "EFK logging stack from kubernetes-manifests/efk-deployment (no deploy.sh flag; applied by hand upstream)"
  default     = false
}

variable "with_istio" {
  type        = bool
  description = "Istio Gateway + VirtualService front door from kubernetes-manifests/k8s-with-istio"
  default     = false
}

variable "with_fault_injection" {
  type        = bool
  description = "The voucher-service v2 fault-injection experiment (deployment/fault-inject-deployment)"
  default     = false
}

# --- credentials -------------------------------------------------------------------------
# No password has a default: a literal credential never sits in the repository, demo or not.
# They come from the gitignored terraform.tfvars (copy terraform.tfvars.example), so a
# `terraform plan` without one prompts for the four passwords and fails under -input=false.
# Upstream's demo values are in hack/deploy/utils.sh and the vendored charts' values.yaml at
# the pinned commit, for a run meant to reproduce upstream. Usernames and database names keep
# upstream's defaults; they are addresses, not secrets.

variable "mysql_user" {
  type    = string
  default = "ts"
}

variable "mysql_password" {
  type        = string
  description = "Password of mysql_user on every train-ticket MySQL release (hack/deploy/utils.sh)"
  sensitive   = true
}

variable "mysql_replication_password" {
  type        = string
  description = "Replication password of every MySQL release; left unset, the RadonDB chart draws a new random one on each upgrade"
  sensitive   = true
}

variable "mysql_database" {
  type    = string
  default = "ts"
}

variable "nacos_db_user" {
  type    = string
  default = "nacos"
}

variable "nacos_db_password" {
  type        = string
  description = "Password of nacos_db_user on the nacosdb release, handed to Nacos through its Secret"
  sensitive   = true
}

variable "nacos_db_name" {
  type    = string
  default = "nacos"
}

variable "rabbitmq_management_endpoint" {
  type        = string
  description = "Management API of the rabbitmq release, as reachable from where terraform runs"
  default     = "http://localhost:15672"
}

variable "rabbitmq_username" {
  type    = string
  default = "guest"
}

variable "rabbitmq_password" {
  type        = string
  description = "Password the rabbitmq provider uses against the management API"
  sensitive   = true
}

variable "skywalking_agent_image" {
  type        = string
  description = "Init-container image that copies the SkyWalking Java agent into each pod"
  default     = "apache/skywalking-java-agent:8.8.0-alpine"
}
