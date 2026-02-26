variable "aws_region" {
  description = "The AWS region to deploy the resources to"
  type        = string
  default     = "us-east-1"
}

variable "s3_bucket_name" {
  description = "The name of the S3 bucket to deploy the resources to"
  type        = string
  default     = "dining-concierge-chatbot-bucket-shihang"
}

variable "opensearch_endpoint" {
  description = "OpenSearch endpoint v2"
  type        = string
}

variable "opensearch_username" {
  description = "OpenSearch username"
  type        = string
}

variable "opensearch_password" {
  description = "OpenSearch password"
  type        = string
}