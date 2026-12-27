provider "aws" {
  region = "ap-northeast-1"

  default_tags {
    tags = {
      Project     = "aws-ai-incident-automation"
      Environment = "shared"
    }
  }
}
