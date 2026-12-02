# AWS DevSecOps — Terraform-managed secure CI/CD pipeline

A portfolio demonstration of automated security gates for a **fictional financial-services application**. Built for a Windows 11 workstation with PowerShell, AWS CLI v2, Terraform and GitHub. **No real financial data or customer records are used.**

## Architecture

`GitHub (main) → CodePipeline Source → CodeBuild (unittest + Bandit) → Manual approval → private S3 deployment bucket`

Terraform provisions CodePipeline, CodeBuild, restricted IAM service roles, private S3 artifact/deployment buckets and CloudWatch logging. An **existing authorised GitHub CodeConnections connection** is supplied to Terraform (Terraform does not create or authorise the GitHub App). Both CodeBuild source and artifact types are `CODEPIPELINE`; no separate CodeBuild GitHub connection is required.

## Files

| Path | Purpose |
|---|---|
| `src/risk.py` | Simple synthetic transaction classification |
| `tests/test_risk.py` | Four unit tests for expected and invalid inputs |
| `site/index.html` | Static output published to S3 |
| `buildspec.yml` | Runs unit tests, Bandit and checks `site/index.html` before artifact upload |
| `terraform/` | AWS resources, variables and dynamic outputs |
| `docs/TROUBLESHOOTING.md` | Fixes learned from live lab debugging |
| `docs/SECURITY.md` | Security design and production gaps |

## Prerequisites

- AWS CLI v2, Terraform, Git and Python installed on Windows 11.
- A **sandbox** AWS account and working IAM Identity Center profile called `security-lab` (or substitute your profile name).
- An AWS CodeConnections GitHub connection in **Available** status and access to your GitHub repository.
- A GitHub repository containing all application files **at its root**, including `site/index.html` and `buildspec.yml`.
- Permissions to create IAM roles and policies, CodeBuild, CodePipeline, CloudWatch log groups and S3 buckets.
- A cost budget/alerts and understanding of usage-based charges.

## 1 — Authenticate (PowerShell)

```powershell
aws sso login --profile security-lab --use-device-code
Remove-Item Env:AWS_ACCESS_KEY_ID,Env:AWS_SECRET_ACCESS_KEY,Env:AWS_SESSION_TOKEN,Env:AWS_SECURITY_TOKEN -ErrorAction SilentlyContinue
$env:AWS_PROFILE = 'security-lab'
$env:AWS_DEFAULT_REGION = 'us-east-1'
aws sts get-caller-identity
```

Confirm that the returned AWS account is the intended **sandbox account**. Do not commit credentials.

## 2 — Test locally

From the repository root:

```powershell
python -m unittest discover -s tests -v
Test-Path .\site\index.html
```

Both should succeed (`OK` for tests; `True` for file existence).

## 3 — Authorise GitHub in AWS Console

In **Developer Tools / CodeConnections → Connections**, configure or reuse a GitHub connection with status **Available**. Grant the GitHub App access to the intended repository. Copy the connection ARN. Authorisation is an interactive Console action.

## 4 — Configure Terraform

```powershell
cd .	terraform
Copy-Item terraform.tfvars.example terraform.tfvars
notepad terraform.tfvars
```

Set the Region, GitHub owner/repository, branch and actual connection ARN. The example uses a separate `banking-devsecops-tf` prefix to avoid conflicting with earlier Console-created resources. **Do not import or overwrite unrelated resources.**

```powershell
terraform init
terraform fmt
terraform validate
terraform plan
```

`terraform plan` is sufficient to preview. To save a plan, use `terraform plan -out=lab.tfplan`. If PowerShell shows `Too many command line arguments` despite correct syntax, review `TF_CLI_ARGS` and `TF_CLI_ARGS_plan` environment variables; alternatively use `terraform apply` and examine its fresh interactive plan. Never run an unreviewed apply.

```powershell
terraform apply
terraform output
```

The outputs are **resource references**. For example `aws_s3_bucket.deploy.bucket`, not unquoted literal names. If state already exists, verify it before applying.

## 5 — Validate the AWS pipeline

In the AWS Console (Region **us-east-1**):

1. **CodeBuild → Build projects**: verify `<name_prefix>-build` exists, with `CODEPIPELINE` source/artifacts and CloudWatch logs.
2. **CodePipeline → Pipelines**: open `<name_prefix>-pipeline`, start a new execution if required.
3. Source should retrieve the chosen GitHub `main` revision.
4. Build should run four Python tests, then Bandit, then the `site/index.html` existence check.
5. Read CodeBuild logs, review manual approval and approve only after checks succeed.
6. Open the private S3 deployment bucket and verify `index.html` exists (no public hosting required).

## 6 — Demonstrate a blocked build

In a temporary test commit to `src/risk.py`, add an intentionally insecure **non-executed** function:

```python
import subprocess

def insecure_example(command):
    subprocess.run(command, shell=True)
```

Commit to the monitored branch; verify Bandit reports the issue and Build fails. Capture redacted evidence. Remove the function in another commit, confirm tests and scan pass, then review/approve release. Do not intentionally run that function.

## 7 — Portfolio evidence

Capture: architecture diagram, Terraform plan (redacted), resource outputs, CodeBuild test/scan logs, failed build blocked from deployment, manual approval and successful S3 artifact. Explain separation of duties, least privilege, release approvals, limitations and costs. **Do not claim production-grade banking security** for this learning example.

## 8 — Cleanup

Back up screenshots and README. Preview `terraform plan -destroy`, then `terraform destroy` after verifying targets. Versioned S3 buckets may require emptying **all versions and delete markers** first. Terraform-managed resources are separate from pre-existing Console-created infrastructure and from the external CodeConnections connection. Check AWS Billing afterward. **Keep Terraform state out of GitHub and do not delete state before cleanup.**

## Validation caveat

Unit tests and local YAML structure can be checked offline. Live AWS/Terraform provider execution requires your credentials, account and service availability; the presence of code does not guarantee a successful deployment in every account.
