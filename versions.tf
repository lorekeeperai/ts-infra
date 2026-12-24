# ts-infra: the train-ticket estate as Terraform.
#
# A rendering of `make deploy DeployArgs="--all"` from the train-ticket monorepo
# (FudanSELab/train-ticket @ 313886e9): the Helm releases hack/deploy/utils.sh installs,
# the Kubernetes objects quickstart-k8s/yamls applies, and the optional monitoring,
# tracing, logging and mesh manifests, as one root module plus local modules.
terraform {
  required_version = ">= 1.5"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.30"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.13"
    }
    rabbitmq = {
      source  = "cyrilgdn/rabbitmq"
      version = "~> 1.8"
    }
  }

  # State is remote so a second operator sees the same estate. The backend is a partial
  # configuration. The key is literal on purpose: another root module can
  # `terraform_remote_state` this one by it, and it is this repository's own path, not an
  # account identifier. The bucket and region are account-specific, so they are supplied at
  # init time from a gitignored `backend.hcl` (copy `backend.hcl.example`):
  #
  #   terraform init -backend-config=backend.hcl
  #
  # Nothing that names an AWS account, bucket or region is committed.
  backend "s3" {
    key = "ts-infra/terraform.tfstate"
  }
}
