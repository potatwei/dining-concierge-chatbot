variable "aws_region" {
  description = "The AWS region to deploy the resources to"
  type        = string
  default     = "us-east-1"
}

variable "yelp_api_key" {
  description = "The API key for DynamoDB access"
  type = string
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