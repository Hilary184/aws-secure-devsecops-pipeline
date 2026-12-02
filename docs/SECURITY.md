# Security model and limitations

**Scope:** Training project, not a production banking system.

- S3 artifact and destination buckets: Block Public Access, default server-side encryption, versioning.
- IAM: separate CodeBuild and CodePipeline roles, scoped to relevant buckets/projects/connection as implemented in Terraform.
- CodeBuild: managed Linux image with unprivileged mode; Python unit tests and Bandit static checks. These do not replace dependency scanning, secret scanning, package signing or a thorough security review.
- Release control: manual approval following passing tests; for genuine separation of duties, use distinct author/approver identities with protected branches and access constraints.
- Logs: CloudWatch build logs with finite retention; consider alerting on failed builds and retained evidence under an organisation's record policy.
- Authentication: temporary IAM Identity Center role credentials for Terraform; no static AWS secrets committed.
- Terraform state: local for learning only. For teamwork/production, adopt an encrypted, access-restricted remote backend with locking and recovery strategy.
- GitHub: repo connection should be restricted to necessary repository access. Protect `main` with required reviews and checks as appropriate.
- No real customer data; sample classification does not represent real fraud detection or PCI-DSS compliance.
- Monitor AWS costs. Budget alerts are not hard limits. Remove resources after lab sessions.
