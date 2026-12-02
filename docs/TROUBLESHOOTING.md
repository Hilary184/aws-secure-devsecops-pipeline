# Troubleshooting playbook — Windows 11 / Terraform / CodePipeline

| Symptom | Cause / diagnostic | Recommended fix |
|---|---|---|
| `aws-cli/1.x` displayed | Old CLI on PATH | Install AWS CLI v2; check `where.exe aws` |
| `aws configure sso` fails | Invalid/missing Identity Center setup or old CLI | Configure SSO with AWS CLI v2; `aws sso login --profile security-lab --use-device-code` |
| `cd .\terraform` tries `C:\Windows\System32\terraform` | Wrong working directory | Use `[Environment]::GetFolderPath('MyDocuments')` and full project path; OneDrive may hold Documents |
| `InvalidClientTokenId` on `terraform plan` | Wrong default credentials | Confirm named SSO STS works, clear `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` env vars; set `AWS_PROFILE` |
| `Too many command line arguments` with plan | Extra args/wrapper/env injection | Run `terraform plan` first; inspect `TF_CLI_ARGS*`; supported syntax is `terraform plan -out=lab.tfplan` |
| `No outputs found` | No root outputs in state or apply not run | Check `terraform state list`; confirm `outputs.tf` uses actual labels; apply planned output-only change |
| `Invalid reference` in `outputs.tf` | Name typed without quotes or resource reference | Use `aws_codepipeline.pipeline.name`, `aws_codebuild_project.build.name`, `aws_s3_bucket.deploy.bucket` |
| `Reference to undeclared resource aws_s3_bucket.deployment` | Actual resource label is `deploy` | Correct output reference to `aws_s3_bucket.deploy.bucket` |
| `Project cannot be found` in CodePipeline | CodeBuild project not created / wrong name or Region | Terraform-managed pipeline references `aws_codebuild_project.build.name`; verify AWS account and `eu-west-2` |
| `UPLOAD_ARTIFACTS: no matching base directory path found for site` | GitHub source revision does not contain root-level `site/index.html` | Verify tracked file on selected branch; buildspec checks `ls -la site` and `test -f site/index.html` before upload |
| Source fails | GitHub connection access missing | Check CodeConnections status `Available` and GitHub App repository permission |
| Build fails during tests or scan | Source or dependency issue | View CodeBuild logs; confirm buildspec, tests and Bandit finding; don't bypass security gate |
| S3 Deploy fails | Bucket permissions or artifact mismatch | Verify `BuildOutput`, destination bucket and CodePipeline role permissions |

## Safe diagnostics

```powershell
Get-Location
Get-ChildItem
aws sts get-caller-identity --profile security-lab
Get-ChildItem Env:AWS* | Select-Object Name
terraform validate
terraform state list
terraform output
```

Never share access keys, tokens, session credentials, private state files or full unredacted build logs publicly.
