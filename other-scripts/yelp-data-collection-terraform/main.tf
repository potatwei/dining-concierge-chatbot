provider "aws" {
  region = var.aws_region
}

resource "aws_dynamodb_table" "yelp_data" {
  name = "YelpData"
  billing_mode = "PAY_PER_REQUEST"

  hash_key = "id"
  attribute {
    name = "id"
    type = "S"
  }

  tags = local.dynamodb_tags

}
data "archive_file" "data_collection" {
  type = "zip"
  source_dir = "${path.module}/../../lambda-functions/data_collection"
  output_path = "${path.module}/data_collection.zip"
}

resource "aws_lambda_function" "yelp_scraper" {
  function_name = "yelp_scraper"
  role = aws_iam_role.yelp_scraper.arn

  runtime = "python3.12"
  timeout = 600
  memory_size = 256
  handler = "data_collection.lambda_handler"

  filename = data.archive_file.data_collection.output_path
  code_sha256 = data.archive_file.data_collection.output_base64sha256

  layers = [aws_lambda_layer_version.requests_layer.arn]

  environment {
    variables = {
      DYNAMODB_TABLE = aws_dynamodb_table.yelp_data.name
      SECRET_NAME = aws_secretsmanager_secret.yelp_api_key.name
      AWS_REGION_VAL = var.aws_region
      OPENSEARCH_ENDPOINT = var.opensearch_endpoint
      OPENSEARCH_USERNAME = var.opensearch_username
      OPENSEARCH_PASSWORD = var.opensearch_password
    }
  }

  tags = local.lambda_tags
}

resource "aws_iam_role" "yelp_scraper" {
  name = "yelp_scraper"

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

resource "aws_iam_role_policy" "lambda_dynamodb" {
  name = "yelp-scraper-dynamodb-access"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:BatchWriteItem",
          "dynamodb:GetItem",
          "dynamodb:Scan",
          "dynamodb:Query"
        ]
        Resource = aws_dynamodb_table.yelp_data.arn
      }
    ]
  })

  role = aws_iam_role.yelp_scraper.id
}

resource "aws_iam_role_policy" "yelp_api_key" {
  name = "yelp-api-key-secrets-access"
  role = aws_iam_role.yelp_scraper.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = aws_secretsmanager_secret.yelp_api_key.arn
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

# add cloudwatch log permission
resource "aws_iam_role_policy_attachment" "data_collection" {
  role       = aws_iam_role.yelp_scraper.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_secretsmanager_secret" "yelp_api_key" {
  name = "yelp_api_key"
  description = "The API key for DynamoDB access"
  recovery_window_in_days = 0

  tags = local.common_tags
}

resource "aws_secretsmanager_secret_version" "yelp_api_key" {
  secret_id = aws_secretsmanager_secret.yelp_api_key.id
  secret_string = var.yelp_api_key
}
