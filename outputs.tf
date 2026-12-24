output "namespace" {
  description = "Namespace every train-ticket workload lives in"
  value       = kubernetes_namespace.train_ticket.metadata[0].name
}

output "gateway_node_port" {
  description = "NodePort of ts-gateway-service, the API entry point"
  value       = kubernetes_service.ts_gateway_service.spec[0].port[0].node_port
}

output "ui_node_port" {
  description = "NodePort of ts-ui-dashboard"
  value       = kubernetes_service.ts_ui_dashboard.spec[0].port[0].node_port
}

# The in-cluster address book: the port each service name answers on. Read by
# operators; reads every Service so a renamed port is caught at plan time.
output "service_ports" {
  description = "Service name -> ClusterIP port"
  value = {
    ts-admin-basic-info-service  = kubernetes_service.ts_admin_basic_info_service.spec[0].port[0].port
    ts-admin-order-service       = kubernetes_service.ts_admin_order_service.spec[0].port[0].port
    ts-admin-route-service       = kubernetes_service.ts_admin_route_service.spec[0].port[0].port
    ts-admin-travel-service      = kubernetes_service.ts_admin_travel_service.spec[0].port[0].port
    ts-admin-user-service        = kubernetes_service.ts_admin_user_service.spec[0].port[0].port
    ts-assurance-service         = kubernetes_service.ts_assurance_service.spec[0].port[0].port
    ts-auth-service              = kubernetes_service.ts_auth_service.spec[0].port[0].port
    ts-avatar-service            = kubernetes_service.ts_avatar_service.spec[0].port[0].port
    ts-basic-service             = kubernetes_service.ts_basic_service.spec[0].port[0].port
    ts-cancel-service            = kubernetes_service.ts_cancel_service.spec[0].port[0].port
    ts-config-service            = kubernetes_service.ts_config_service.spec[0].port[0].port
    ts-consign-price-service     = kubernetes_service.ts_consign_price_service.spec[0].port[0].port
    ts-consign-service           = kubernetes_service.ts_consign_service.spec[0].port[0].port
    ts-contacts-service          = kubernetes_service.ts_contacts_service.spec[0].port[0].port
    ts-delivery-service          = kubernetes_service.ts_delivery_service.spec[0].port[0].port
    ts-execute-service           = kubernetes_service.ts_execute_service.spec[0].port[0].port
    ts-food-delivery-service     = kubernetes_service.ts_food_delivery_service.spec[0].port[0].port
    ts-food-service              = kubernetes_service.ts_food_service.spec[0].port[0].port
    ts-gateway-service           = kubernetes_service.ts_gateway_service.spec[0].port[0].port
    ts-inside-payment-service    = kubernetes_service.ts_inside_payment_service.spec[0].port[0].port
    ts-news-service              = kubernetes_service.ts_news_service.spec[0].port[0].port
    ts-notification-service      = kubernetes_service.ts_notification_service.spec[0].port[0].port
    ts-order-other-service       = kubernetes_service.ts_order_other_service.spec[0].port[0].port
    ts-order-service             = kubernetes_service.ts_order_service.spec[0].port[0].port
    ts-payment-service           = kubernetes_service.ts_payment_service.spec[0].port[0].port
    ts-preserve-other-service    = kubernetes_service.ts_preserve_other_service.spec[0].port[0].port
    ts-preserve-service          = kubernetes_service.ts_preserve_service.spec[0].port[0].port
    ts-price-service             = kubernetes_service.ts_price_service.spec[0].port[0].port
    ts-rebook-service            = kubernetes_service.ts_rebook_service.spec[0].port[0].port
    ts-route-plan-service        = kubernetes_service.ts_route_plan_service.spec[0].port[0].port
    ts-route-service             = kubernetes_service.ts_route_service.spec[0].port[0].port
    ts-seat-service              = kubernetes_service.ts_seat_service.spec[0].port[0].port
    ts-security-service          = kubernetes_service.ts_security_service.spec[0].port[0].port
    ts-station-food-service      = kubernetes_service.ts_station_food_service.spec[0].port[0].port
    ts-station-service           = kubernetes_service.ts_station_service.spec[0].port[0].port
    ts-ticket-office-service     = kubernetes_service.ts_ticket_office_service.spec[0].port[0].port
    ts-train-food-service        = kubernetes_service.ts_train_food_service.spec[0].port[0].port
    ts-train-service             = kubernetes_service.ts_train_service.spec[0].port[0].port
    ts-travel-plan-service       = kubernetes_service.ts_travel_plan_service.spec[0].port[0].port
    ts-travel-service            = kubernetes_service.ts_travel_service.spec[0].port[0].port
    ts-travel2-service           = kubernetes_service.ts_travel2_service.spec[0].port[0].port
    ts-ui-dashboard              = kubernetes_service.ts_ui_dashboard.spec[0].port[0].port
    ts-user-service              = kubernetes_service.ts_user_service.spec[0].port[0].port
    ts-verification-code-service = kubernetes_service.ts_verification_code_service.spec[0].port[0].port
    ts-voucher-service           = kubernetes_service.ts_voucher_service.spec[0].port[0].port
    ts-wait-order-service        = kubernetes_service.ts_wait_order_service.spec[0].port[0].port
  }
}

output "nacos_config_map" {
  description = "ConfigMap every service reads NACOS_ADDRS from"
  value       = local.nacos_config_map
}

output "rabbitmq_queues" {
  description = "Queues provisioned for the services' AMQP traffic"
  value       = [rabbitmq_queue.email.name, rabbitmq_queue.food_delivery.name]
}
