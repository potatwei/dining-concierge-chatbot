locals {
  common_tags = {
    company = "cloud-computing"
    project = "dining-concierge-chatbot"
  }

  s3_tags = merge(local.common_tags,
    { resource = "s3-static-site" }
  )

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