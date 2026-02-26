# api gateway
resource "aws_api_gateway_rest_api" "L0_diningChatbot" {
  name = "AI Customer Service API"
  endpoint_configuration {
    types = ["REGIONAL"]
  }

  body = jsonencode(yamldecode(templatefile("${path.module}/../api/swagger/swagger.yaml", {
    lambda_invoke_arn = aws_lambda_function.L0_diningChatbot.invoke_arn
  })))

  tags = local.api_gateway
}

resource "aws_api_gateway_deployment" "L0_diningChatbot" {
  rest_api_id = aws_api_gateway_rest_api.L0_diningChatbot.id

  triggers = {
    redeployment = sha1(jsonencode(aws_api_gateway_rest_api.L0_diningChatbot.body))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "L0_diningChatbot" {
  deployment_id = aws_api_gateway_deployment.L0_diningChatbot.id
  rest_api_id   = aws_api_gateway_rest_api.L0_diningChatbot.id
  stage_name    = "dev"
}

