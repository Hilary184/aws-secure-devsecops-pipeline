data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  artifacts_bucket = "${var.name_prefix}-pipeline-${data.aws_caller_identity.current.account_id}"
  deploy_bucket    = "${var.name_prefix}-deploy-${data.aws_caller_identity.current.account_id}"
  build_name       = "${var.name_prefix}-build"
  pipeline_name    = "${var.name_prefix}-pipeline"
}

resource "aws_s3_bucket" "artifacts" {
  bucket = local.artifacts_bucket
}
resource "aws_s3_bucket" "deploy" {
  bucket = local.deploy_bucket
}
resource "aws_s3_bucket_public_access_block" "artifacts" {
  bucket                  = aws_s3_bucket.artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_public_access_block" "deploy" {
  bucket                  = aws_s3_bucket.deploy.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
resource "aws_s3_bucket_server_side_encryption_configuration" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}
resource "aws_s3_bucket_server_side_encryption_configuration" "deploy" {
  bucket = aws_s3_bucket.deploy.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}
resource "aws_s3_bucket_versioning" "deploy" {
  bucket = aws_s3_bucket.deploy.id
  versioning_configuration { status = "Enabled" }
}
resource "aws_s3_bucket_versioning" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_cloudwatch_log_group" "build" {
  name              = "/aws/codebuild/${local.build_name}"
  retention_in_days = 7
}

resource "aws_iam_role" "build" {
  name = "${var.name_prefix}-codebuild-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "codebuild.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}
resource "aws_iam_role_policy" "build" {
  name = "${var.name_prefix}-codebuild-policy"
  role = aws_iam_role.build.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${trimsuffix(aws_cloudwatch_log_group.build.arn, ":*")}:*"
      },
      {
        Effect = "Allow"
        Action = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject"]
        Resource = "${aws_s3_bucket.artifacts.arn}/*"
      },
      {
        Effect = "Allow"
        Action = ["s3:GetBucketLocation", "s3:ListBucket"]
        Resource = aws_s3_bucket.artifacts.arn
      }
    ]
  })
}

resource "aws_codebuild_project" "build" {
  name         = local.build_name
  description  = "Python tests and Bandit SAST before release"
  service_role = aws_iam_role.build.arn
  build_timeout = 15
  artifacts { type = "CODEPIPELINE" }
  environment {
    compute_type                = "BUILD_GENERAL1_SMALL"
    image                       = "aws/codebuild/amazonlinux-x86_64-standard:5.0"
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    privileged_mode             = false
  }
  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec.yml"
  }
  logs_config {
    cloudwatch_logs {
      group_name = aws_cloudwatch_log_group.build.name
      status     = "ENABLED"
    }
  }
  depends_on = [aws_iam_role_policy.build]
}

resource "aws_iam_role" "pipeline" {
  name = "${var.name_prefix}-codepipeline-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "codepipeline.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}
resource "aws_iam_role_policy" "pipeline" {
  name = "${var.name_prefix}-codepipeline-policy"
  role = aws_iam_role.pipeline.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:GetObject", "s3:GetObjectVersion", "s3:PutObject", "s3:PutObjectAcl"]
        Resource = ["${aws_s3_bucket.artifacts.arn}/*", "${aws_s3_bucket.deploy.arn}/*"]
      },
      {
        Effect = "Allow"
        Action = ["s3:GetBucketLocation", "s3:ListBucket", "s3:GetBucketVersioning"]
        Resource = [aws_s3_bucket.artifacts.arn, aws_s3_bucket.deploy.arn]
      },
      {
        Effect = "Allow"
        Action = ["codebuild:StartBuild", "codebuild:BatchGetBuilds"]
        Resource = aws_codebuild_project.build.arn
      },
      {
        Effect = "Allow"
        Action = ["codeconnections:UseConnection", "codestar-connections:UseConnection"]
        Resource = var.connection_arn
      }
    ]
  })
}

resource "aws_codepipeline" "pipeline" {
  name          = local.pipeline_name
  role_arn      = aws_iam_role.pipeline.arn
  pipeline_type = "V2"
  execution_mode = "QUEUED"
  artifact_store {
    location = aws_s3_bucket.artifacts.bucket
    type     = "S3"
  }
  stage {
    name = "Source"
    action {
      name             = "GitHubSource"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeStarSourceConnection"
      version          = "1"
      output_artifacts = ["SourceOutput"]
      configuration = {
        ConnectionArn    = var.connection_arn
        FullRepositoryId = var.github_repository
        BranchName       = var.github_branch
        OutputArtifactFormat = "CODE_ZIP"
        DetectChanges = "true"
      }
    }
  }
  stage {
    name = "Build"
    action {
      name             = "SecurityScan"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      version          = "1"
      input_artifacts  = ["SourceOutput"]
      output_artifacts = ["BuildOutput"]
      configuration = {
        ProjectName = aws_codebuild_project.build.name
      }
    }
  }
  stage {
    name = "SecurityApproval"
    action {
      name     = "ReviewSecurityResults"
      category = "Approval"
      owner    = "AWS"
      provider = "Manual"
      version  = "1"
      configuration = {
        CustomData = "Review CodeBuild unit tests, Bandit results, and the source commit before approval."
      }
    }
  }
  stage {
    name = "Deploy"
    action {
      name            = "DeployApprovedArtifact"
      category        = "Deploy"
      owner           = "AWS"
      provider        = "S3"
      version         = "1"
      input_artifacts = ["BuildOutput"]
      configuration = {
        BucketName = aws_s3_bucket.deploy.bucket
        Extract    = "true"
      }
    }
  }
  depends_on = [
    aws_iam_role_policy.pipeline,
    aws_s3_bucket_public_access_block.artifacts,
    aws_s3_bucket_public_access_block.deploy,
    aws_s3_bucket_server_side_encryption_configuration.artifacts,
    aws_s3_bucket_server_side_encryption_configuration.deploy
  ]
}
