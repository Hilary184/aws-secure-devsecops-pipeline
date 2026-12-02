variable "aws_region" {
  type    = string
  default = "eu-west-2"
}
variable "github_repository" {
  description = "GitHub owner/repository, e.g. YOUR_USERNAME/aws-secure-devsecops-pipeline"
  type        = string
}
variable "github_branch" {
  type    = string
  default = "main"
}
variable "connection_arn" {
  description = "ARN of an AVAILABLE GitHub CodeConnections connection created/authorised in the AWS Console"
  type        = string
}
variable "name_prefix" {
  type    = string
  default = "banking-devsecops-tf"
}
