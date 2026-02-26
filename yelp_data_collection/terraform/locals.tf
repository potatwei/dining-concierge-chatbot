locals {
  common_tags = {
    company = "cloud-computing"
    project = "dining-concierge-chatbot"
  }

  dynamodb_tags = merge(local.common_tags,
    { resource = "dynamodb"}
  )

  lambda_tags = merge(local.common_tags,
    { resource = "lambda" }
  )
}