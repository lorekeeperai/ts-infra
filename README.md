# ts-infra

Terraform infrastructure for the [FudanSELab train-ticket](https://github.com/FudanSELab/train-ticket)
reference microservice system.

train-ticket is a 40-plus-service railway booking benchmark. Upstream deploys it with a mix of
`make deploy` shell scripts, hand-written Kubernetes manifests and Helm charts. This repository is
a complementary rendering of that deployment as a single Terraform root module: every service the
monorepo builds, the platform they register with (Nacos), the databases and queues they use
(MySQL, RabbitMQ), and the optional monitoring, tracing, logging and service-mesh layers. It
contains infrastructure only; the application code stays in the upstream repository, and the
images are pulled from the upstream `codewisdom` registry.

The rendering follows the upstream monorepo at commit `313886e9` (2022-11-01).

## What it deploys

| Upstream source | Here | Shape |
|---|---|---|
| `hack/deploy/utils.sh` `deploy_infrastructures` | `platform.tf` + `charts/` | 3 `helm_release`: `nacosdb` (MySQL), `nacos`, `rabbitmq` |
| `hack/deploy/utils.sh` `deploy_tt_mysql_*` | `databases.tf` | one shared `tsdb` MySQL release, or one per service with `independent_db`; a `Secret` per database-backed service |
| `quickstart-k8s/yamls/deploy.yaml.sample` + `svc.yaml` | `services-*.tf` | 46 `kubernetes_deployment` + 46 `kubernetes_service`, grouped by domain (admin, edge, food, identity, order, travel) |
| the services' `config/Queues.java` | `messaging.tf` | 2 `rabbitmq_queue`: `email`, `food_delivery` |
| `kubernetes-manifests/prometheus` | `modules/prometheus` | Prometheus, Alertmanager, Grafana, node-exporter, kube-state-metrics, alertsnitch |
| `kubernetes-manifests/skywalking` | `modules/skywalking` | Elasticsearch 7, SkyWalking OAP server and UI |
| `k8s-with-jaeger` | `modules/jaeger` | Jaeger all-in-one and its Services |
| `kubernetes-manifests/efk-deployment` | `modules/efk` | Elasticsearch StatefulSet, fluentd DaemonSet, Kibana |
| `k8s-with-istio/trainticket-gateway.yaml` | `mesh.tf` + `files/istio/` | Istio Gateway and the 40-route VirtualService |
| `fault-inject-deployment/` | `mesh.tf` | voucher-service v2 with a DestinationRule/VirtualService traffic split |

## Deployment profiles

The flags of upstream's `deploy.sh` are variables:

| Variable | Default | Upstream flag |
|---|---|---|
| `independent_db` | `true` | `--independent-db` |
| `with_monitoring` | `true` | `--with-monitoring` |
| `tracing` | `"skywalking"` | `--with-tracing` (`skywalking`, `jaeger` or `none`) |
| `with_logging` | `false` | EFK stack, applied by hand upstream |
| `with_istio` | `false` | Istio front door, applied by hand upstream |
| `with_fault_injection` | `false` | fault-injection experiment, applied by hand upstream |

Two var files reproduce the upstream entry points: `all.tfvars` is
`make deploy DeployArgs="--all"` (also the defaults), `quickstart.tfvars` is a bare `make deploy`.
`namespace`, `image_registry` and `replicas` map to the Makefile's `Namespace=`, `Repo=` and
the single replica upstream runs.

## Running it

Requirements: Terraform `>= 1.5` (or OpenTofu), a Kubernetes cluster reachable through a
kubeconfig, and for the queues the RabbitMQ management API reachable from where Terraform runs
(`kubectl port-forward svc/rabbitmq 15672` and the default `rabbitmq_management_endpoint`).
Providers are `hashicorp/kubernetes`, `hashicorp/helm` and `cyrilgdn/rabbitmq`; the lock file
is committed.

### Operator settings

Nothing account-specific is committed. Two gitignored files carry it, each with a committed
`.example` to copy from:

| File | Holds | Read by |
|---|---|---|
| `backend.hcl` | S3 bucket and region for remote state; optionally profile and locking | `terraform init -backend-config=backend.hcl` |
| `terraform.tfvars` | kubeconfig, context, namespace, registry, feature flags, credentials | every `plan` and `apply`, automatically |

```sh
cp backend.hcl.example      backend.hcl        # fill in bucket and region
cp terraform.tfvars.example terraform.tfvars   # fill in cluster and credentials
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```

#### What `init` needs

`terraform init` configures the S3 backend and nothing else, so it reads `backend.hcl` and
your AWS credentials. It does not read `terraform.tfvars`.

| Setting | Required | Notes |
|---|---|---|
| `bucket` | yes | S3 bucket for the state. Missing: `init` stops with "Missing Required Value". Nonexistent: `init` stops with an S3 error. Create it beforehand with versioning on. |
| `region` | yes | region of that bucket; `AWS_REGION` in the environment also satisfies it |
| `key` | set in `versions.tf` | `ts-infra/terraform.tfstate`, literal so a sibling root module can `terraform_remote_state` this one; not in `backend.hcl` |
| AWS credentials | yes | the default chain (environment variables, `AWS_PROFILE`, an instance or task role) or `profile` in `backend.hcl`; read and write on the bucket |
| `encrypt`, `use_lockfile`, `dynamodb_table` | no | encryption at rest and state locking; see `backend.hcl.example` |

#### What `plan` and `apply` need

Every variable has a default except the four passwords, which have none on purpose and must
be set in `terraform.tfvars` or with `-var`:

| Variable | Used by |
|---|---|
| `mysql_password` | every train-ticket MySQL release and the per-service Secrets |
| `mysql_replication_password` | replication user of every MySQL release |
| `nacos_db_password` | the `nacosdb` release and the Nacos Secret |
| `rabbitmq_password` | the `rabbitmq` provider, against the management API |

Without them `terraform plan` prompts, and `-input=false` fails. The cluster settings
(`kubeconfig`, `kube_context`, `namespace`, `image_registry`) default to the current
kubeconfig context, the `train-ticket` namespace and upstream's registry.

The deployment profiles layer on top of `terraform.tfvars`:
`terraform plan -var-file=quickstart.tfvars` overrides the feature flags and keeps the cluster
settings and credentials.

To run with local state instead, for a throwaway cluster, add a `backend_override.tf`
containing `terraform { backend "local" {} }` next to `versions.tf`; the gitignore already
excludes override files. `terraform init -backend=false` is enough for `fmt` and `validate`.

No credential is committed, demo or otherwise: the four passwords have no default, the
vendored charts' default passwords are blank, and every release sets its passwords through
`set_sensitive`. Upstream's demo values live in its `hack/deploy/utils.sh` and chart
`values.yaml` at the pinned commit, for a run meant to reproduce upstream.

## Design notes

**Service names are literal.** Every service Deployment and Service is written out as its own
resource with a literal `name`, following upstream's hand-written `deploy.yaml.sample`, rather
than generated with `for_each`. The per-service MySQL releases and Secrets, which upstream
renders with a shell loop, use `for_each`. The repository also serves as the infrastructure
member of a multi-repository train-ticket estate used to evaluate cross-repository code
analysis, and a literal name is what lets a static reader tell which service a resource
provisions.

**Two upstream quirks are reproduced, not repaired.**

- Upstream's `svc.yaml` has no Service for `ts-food-delivery-service` or
  `ts-wait-order-service`, though both have Deployments and both are addressed by name from
  other services. Services are declared here for both, with a comment saying so.
- The Istio VirtualService routes to `ts-ticketinfo-service` and `kafka`, neither of which the
  pinned commit builds. The YAML is kept byte-identical to upstream.

**One upstream defect is repaired.** The vendored nacos chart's Secret template read the key
`passowrd`, a misspelling of the `nacos.db.password` its own README documents and this
repository sets, so the configured password never reached Nacos and the chart default did.
The key is corrected, the default passwords in the mysql and nacos `values.yaml` are blanked
and the mysql chart's README no longer quotes them, because no literal credential may be
committed here. Those two charts are the only
vendored files that differ from upstream.

## Layout

```
services-*.tf      one Deployment + Service pair per train-ticket service, by domain
platform.tf        Nacos, its MySQL, RabbitMQ (Helm releases from charts/)
databases.tf       per-service or shared MySQL, and the per-service Secrets
messaging.tf       RabbitMQ queues
observability.tf   wires the prometheus / skywalking / jaeger / efk modules
mesh.tf            Istio gateway, VirtualService, fault-injection split
images.tf          image names and tags
locals.tf, variables.tf, outputs.tf, providers.tf, versions.tf, namespace.tf
backend.hcl.example, terraform.tfvars.example   templates for the two gitignored operator files
all.tfvars, quickstart.tfvars                    the two upstream deployment profiles
charts/            vendored Helm charts: mysql, nacos, rabbitmq
modules/           efk, jaeger, prometheus, skywalking
files/istio/       upstream Istio YAML, unchanged
```
