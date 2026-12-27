# Terraform State 専用バケット
resource "aws_s3_bucket" "terraform_state" {
  bucket = "ai-incident-shared-s3-tfstate"
}

resource "aws_s3_bucket_versioning" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "terraform_state" {
  bucket     = aws_s3_bucket.terraform_state.id
  depends_on = [aws_s3_bucket_versioning.terraform_state]

  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"

    # バケット内の全オブジェクトに適用する。
    filter {}

    # 旧版になってから30日が経過し、かつ直近の旧10世代から外れた版だけを削除する。
    noncurrent_version_expiration {
      noncurrent_days           = 30
      newer_noncurrent_versions = 10
    }
  }
}

# State の保存時に使うデフォルトの暗号化方式を SSE-S3 に設定する。
resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  # 公開 ACL を付けようとする操作を拒否する。
  block_public_acls = true
  # アクセス判定時に、ACL による公開許可を無視する。
  ignore_public_acls = true

  # S3 が公開と判定するバケットポリシーの保存を拒否する。
  block_public_policy = true
  # 公開ポリシーがある場合、アクセスを同一アカウント内の許可対象と AWS サービスに限定する。
  restrict_public_buckets = true
}

# バケットとその中の全オブジェクトへの HTTP 通信を拒否する。
data "aws_iam_policy_document" "terraform_state" {
  statement {
    sid    = "DenyInsecureTransport"
    effect = "Deny"

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.terraform_state.arn,
      "${aws_s3_bucket.terraform_state.arn}/*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

# 生成したポリシーを State 専用バケットに設定する。
resource "aws_s3_bucket_policy" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id
  policy = data.aws_iam_policy_document.terraform_state.json
}
