# lambda function

# L0_diningChatbot
data "archive_file" "L0_diningChatbot" {
  type        = "zip"
  source {
    content  = templatefile("${path.module}/../../lambda-functions/${local.L0_diningChatbot_name}/diningChatbot.py", {
      lex_bot_id = local.lex_bot_id,
      lex_bot_alias_id = local.lex_bot_alias_id
    })
    filename = "diningChatbot.py"
  }
  output_path = "${path.module}/../../lambda-functions/${local.L0_diningChatbot_name}.zip"
}

resource "aws_iam_role" "L0_diningChatbot" {
  name = local.L0_diningChatbot_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = local.lambda_tags
}

resource "aws_lambda_function" "L0_diningChatbot" {
  function_name = local.L0_diningChatbot_name
  role          = aws_iam_role.L0_diningChatbot.arn

  runtime = "python3.12"
  handler = "diningChatbot.lambda_handler"
  timeout = 10

  filename    = data.archive_file.L0_diningChatbot.output_path
  code_sha256 = data.archive_file.L0_diningChatbot.output_base64sha256

  tags = local.lambda_tags
}

resource "aws_lambda_permission" "apigw_l0" {
  statement_id  = "AllowL0ChatbotAPIInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.L0_diningChatbot.function_name
  principal     = "apigateway.amazonaws.com"

  source_arn = "${aws_api_gateway_rest_api.L0_diningChatbot.execution_arn}/*"
}

resource "aws_iam_role_policy" "lambda_lex" {
  name = "lambda_lex"
  role = aws_iam_role.L0_diningChatbot.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "lex:RecognizeText"
        ]
        Resource = local.lex_arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "l0_lambda_logs" {
  role       = aws_iam_role.L0_diningChatbot.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}
# L0_diningChatbot ends

# L1_LexSQSFulfillment
# zip function for uploading
data "archive_file" "L1_LexSQSFulfillment" {
  type = "zip"
  source {
    content  = templatefile("${path.module}/../../lambda-functions/${local.L1_LexSQSFulfillment_name}/LexSQSFulfillment.py", {
      queue_url = aws_sqs_queue.email_requests_queue.url,
    })
    filename = "LexSQSFulfillment.py"
  }
  output_path = "${path.module}/../../lambda-functions/${local.L1_LexSQSFulfillment_name}.zip"
}

# create a role for the function
resource "aws_iam_role" "L1_LexSQSFulfillment" {
  name = local.L1_LexSQSFulfillment_role_name

  assume_role_policy = jsonencode({ # allow lambda to use this role
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = local.lambda_tags
}

# create lambda using the zipped function
resource "aws_lambda_function" "L1_LexSQSFulfillment" {
  function_name = local.L1_LexSQSFulfillment_name
  role          = aws_iam_role.L1_LexSQSFulfillment.arn

  runtime = "python3.12"
  handler = "LexSQSFulfillment.lambda_handler"
  timeout = 10

  filename    = data.archive_file.L1_LexSQSFulfillment.output_path
  code_sha256 = data.archive_file.L1_LexSQSFulfillment.output_base64sha256

  tags = local.lambda_tags
}

# allow lex to invoke this function
resource "aws_lambda_permission" "lex_l1" {
  statement_id  = "AllowL1LexInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.L1_LexSQSFulfillment.function_name
  principal     = "lexv2.amazonaws.com" # allow lex bots

  source_arn = local.lex_arn # restrict to this alias only
}

# add cloudwatch log permission
resource "aws_iam_role_policy_attachment" "l1_lambda_logs" {
  role       = aws_iam_role.L1_LexSQSFulfillment.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# give SQS send permission to L1
resource "aws_iam_role_policy" "l1_add_sqs" {
  name = "l1-add-to-sqs"
  role = aws_iam_role.L1_LexSQSFulfillment.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sqs:SendMessage"
        Resource = aws_sqs_queue.email_requests_queue.arn
      }
    ]
  })
}
# L1 ends

# L2_FromSQSToEmail
# zip function for uploading
data "archive_file" "L2_FromSQSToEmail" {
  type = "zip"
  source_dir = "${path.module}/../../lambda-functions/${local.L2_FromSQSToEmail_name}"
  output_path = "${path.module}/../../lambda-functions/${local.L2_FromSQSToEmail_name}.zip"
}

# create a role for the function
resource "aws_iam_role" "L2_FromSQSToEmail" {
  name = local.L2_FromSQSToEmail_role_name

  assume_role_policy = jsonencode({ # allow lambda to use this role
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = local.lambda_tags
}

# create lambda using the zipped function
resource "aws_lambda_function" "L2_FromSQSToEmail" {
  function_name = local.L2_FromSQSToEmail_name
  role          = aws_iam_role.L2_FromSQSToEmail.arn

  runtime = "python3.12"
  handler = "FromSQSToEmail.lambda_handler"
  timeout = 600
  memory_size = 256

  filename    = data.archive_file.L2_FromSQSToEmail.output_path
  code_sha256 = data.archive_file.L2_FromSQSToEmail.output_base64sha256

  tags = local.lambda_tags
  layers = [aws_lambda_layer_version.requests_layer.arn]

  environment {
    variables = {
      SQS_URL = aws_sqs_queue.email_requests_queue.url
      OPENSEARCH_ENDPOINT = var.opensearch_endpoint
      OPENSEARCH_USERNAME = var.opensearch_username
      OPENSEARCH_PASSWORD = var.opensearch_password
    }
  }
}

# add cloudwatch log permission
resource "aws_iam_role_policy_attachment" "l2_lambda_logs" {
  role       = aws_iam_role.L2_FromSQSToEmail.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# give LF2 get permission to SQS
resource "aws_iam_role_policy" "l2_get_sqs" {
  name = "l2-get-from-sqs"
  role = aws_iam_role.L2_FromSQSToEmail.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:GetQueueAttributes",
          "sqs:DeleteMessage",
        ]
        Resource = aws_sqs_queue.email_requests_queue.arn
      }
    ]
  })
}

resource "aws_iam_role_policy" "l2_get_db" {
  name = "l2-get-from-dynamodb"
  role = aws_iam_role.L2_FromSQSToEmail.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
        ]
        Resource = "arn:aws:dynamodb:us-east-1:453194202463:table/YelpData"
      }
    ]
  })
}

resource "aws_iam_role_policy" "l2_send_ses" {
  name = "l2-send-ses"
  role = aws_iam_role.L2_FromSQSToEmail.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ses:SendEmail",
          "ses:SendRawEmail",
        ]
        Resource = "*"
      }
    ]
  })
}

resource "null_resource" "lambda_layer" {
  provisioner "local-exec" {
    command = <<EOT
      mkdir -p ${path.module}/lambda_layer/python
      pip install requests -t ${path.module}/lambda_layer/python
    EOT
  }

  triggers = {
    always_run = timestamp()
  }
}


data "archive_file" "lambda_layer" {
  type        = "zip"
  source_dir  = "${path.module}/lambda_layer"
  output_path = "${path.module}/lambda_layer.zip"
  depends_on  = [null_resource.lambda_layer]
}

resource "aws_lambda_layer_version" "requests_layer" {
  filename            = data.archive_file.lambda_layer.output_path
  source_code_hash    = data.archive_file.lambda_layer.output_base64sha256
  layer_name          = "requests-layer"
  compatible_runtimes = ["python3.12"]
}
