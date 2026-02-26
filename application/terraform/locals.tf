locals {
  common_tags = {
    company = "cloud-computing"
    project = "dining-concierge-chatbot"
  }

  s3_tags = merge(local.common_tags,
    { resource = "s3-static-site" }
  )

  lambda_tags = merge(local.common_tags,
    { resource = "lambda" }
  )

  api_gateway = merge(local.common_tags,
    { resource = "api_gateway" }
  )

  sqs_tags = merge(local.common_tags,
    { resource = "sqs" }
  )

  L0_diningChatbot_name = "L0_diningChatbot"
  L0_diningChatbot_role_name = "${local.L0_diningChatbot_name}_execution_role"

  L1_LexSQSFulfillment_name = "L1_LexSQSFulfillment"
  L1_LexSQSFulfillment_role_name = "${local.L1_LexSQSFulfillment_name}_execution_role"

  L2_FromSQSToEmail_name = "L2_FromSQSToEmail"
  L2_FromSQSToEmail_role_name = "${local.L2_FromSQSToEmail_name}_execution_role"

  lex_bot_id = "HDWGIGMTPO"
  lex_bot_alias_id = "VEWK7WIH9Y"
  lex_arn = "arn:aws:lex:us-east-1:453194202463:bot-alias/${local.lex_bot_id}/${local.lex_bot_alias_id}"

  mime_types = {
    ".html" = "text/html"
    ".css"  = "text/css"
    ".js"   = "application/javascript"
    ".json" = "application/json"
    ".png"  = "image/png"
    ".jpg"  = "image/jpeg"
    ".gif"  = "image/gif"
    ".svg"  = "image/svg+xml"
    ".ico"  = "image/x-icon"
    ".yaml" = "application/x-yaml"
    ".md"   = "text/markdown"
  }
}
