resource "aws_sqs_queue" "email_requests_queue" {
  name                      = "email-requests-queue.fifo"

  delay_seconds             = 30
  max_message_size          = 26214
  message_retention_seconds = 86400
  receive_wait_time_seconds = 5
  fifo_queue = true

  tags = local.sqs_tags
}

