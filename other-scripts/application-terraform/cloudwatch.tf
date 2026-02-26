resource "aws_cloudwatch_event_rule" "every_minute" {
  name                = "trigger-l2-every-minute"
  schedule_expression = "rate(1 minute)"
}

resource "aws_cloudwatch_event_target" "l2_target" {
  rule      = aws_cloudwatch_event_rule.every_minute.name
  target_id = "L2FromSQSToEmail"
  arn       = aws_lambda_function.L2_FromSQSToEmail.arn
}

resource "aws_lambda_permission" "allow_cloudwatch" {
  statement_id  = "AllowCloudWatchInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.L2_FromSQSToEmail.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.every_minute.arn
}
