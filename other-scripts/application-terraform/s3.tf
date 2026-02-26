# s3 static site
resource "aws_s3_bucket" "site" {
  bucket = var.s3_bucket_name
  tags   = local.s3_tags
}

resource "aws_s3_bucket_policy" "site" {
  bucket = aws_s3_bucket.site.id
  policy = jsonencode({
    "Version" : "2012-10-17",
    "Statement" : [
      {
        "Sid" : "PublicReadGetObject",
        "Effect" : "Allow",
        "Principal" : "*",
        "Action" : [
          "s3:GetObject"
        ],
        "Resource" : [
          "${aws_s3_bucket.site.arn}/*"
        ]
      }
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.site]
}

resource "aws_s3_bucket_public_access_block" "site" {
  bucket = aws_s3_bucket.site.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_website_configuration" "site" {
  bucket = aws_s3_bucket.site.id

  index_document {
    suffix = "chat.html"
  }
}

resource "aws_s3_object" "site_files" {
  bucket = aws_s3_bucket.site.id

  for_each = {
    for file in fileset("${path.module}/../../frontend/", "**/*.*") : 
    file => file
    if !endswith(file, ".tftpl") && !endswith(file, ".md") && !endswith(file, ".DS_Store")
  }

  key          = each.value
  source       = "${path.module}/../../frontend/${each.value}"
  content_type = lookup(local.mime_types, regex("\\.[^.]+$", each.value), "application/octet-stream")
  etag         = filemd5("${path.module}/../../frontend/${each.value}")
  tags         = local.s3_tags
}

resource "aws_s3_object" "apig_client" {
  bucket = aws_s3_bucket.site.id
  key = "assets/js/sdk/apigClient.js"
  content = templatefile("${path.module}/../../frontend/assets/js/sdk/apigClient.js.tftpl", {
    invoke_url = "${aws_api_gateway_stage.L0_diningChatbot.invoke_url}"
  })
  content_type = "application/javascript"
  etag = md5(templatefile("${path.module}/../../frontend/assets/js/sdk/apigClient.js.tftpl", {
    invoke_url = "${aws_api_gateway_stage.L0_diningChatbot.invoke_url}"
  }))
  tags = local.s3_tags
}