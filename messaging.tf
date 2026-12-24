# The two AMQP queues the services exchange messages over. Each service's Spring
# configuration declares the same queue as a bean (config/Queues.java), so the broker
# would create it on first use; owning it here makes it durable across service restarts
# and gives the queue one declaring place.
#
#   email          <- ts-preserve-service, ts-preserve-other-service   -> ts-notification-service
#   food_delivery  <- ts-food-service                                  -> ts-delivery-service

resource "rabbitmq_vhost" "train_ticket" {
  name = "/"
}

resource "rabbitmq_queue" "email" {
  name  = "email"
  vhost = rabbitmq_vhost.train_ticket.name

  settings {
    durable     = true
    auto_delete = false
  }

  depends_on = [helm_release.rabbitmq]
}

resource "rabbitmq_queue" "food_delivery" {
  name  = "food_delivery"
  vhost = rabbitmq_vhost.train_ticket.name

  settings {
    durable     = true
    auto_delete = false
  }

  depends_on = [helm_release.rabbitmq]
}
