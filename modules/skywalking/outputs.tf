output "oap_address" {
  description = "gRPC address the SkyWalking agents report to (SW_AGENT_COLLECTOR_BACKEND_SERVICES)"
  value       = "${kubernetes_service.skywalking.metadata[0].name}:11800"
}

output "ui_node_port" {
  value = kubernetes_service.skywalking_ui.spec[0].port[0].node_port
}
