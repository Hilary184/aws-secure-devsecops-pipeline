output "pipeline_name" {
  description = "Terraform-managed CodePipeline name"
  value       = aws_codepipeline.pipeline.name
}

output "build_project_name" {
  description = "Terraform-managed CodeBuild project name"
  value       = aws_codebuild_project.build.name
}

output "deployment_bucket" {
  description = "Private destination bucket name (resource label is deploy)"
  value       = aws_s3_bucket.deploy.bucket
}

output "artifact_bucket" {
  description = "Private CodePipeline artifact bucket name"
  value       = aws_s3_bucket.artifacts.bucket
}
