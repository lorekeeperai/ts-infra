# `make deploy DeployArgs="--all"`: a MySQL cluster per service, SkyWalking-instrumented
# Deployments, Prometheus stack. (The defaults in variables.tf are this profile.)
independent_db  = true
with_monitoring = true
tracing         = "skywalking"
