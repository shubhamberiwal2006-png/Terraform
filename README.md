# Terraform AWS Workshop — Shubham Beriwal

A Flask API (5000) and Express registration UI (3000), reused from the previous assignment. All cloud resources are created by Terraform. The three deployments are independent and should be created and destroyed one at a time. **This is a lab, not a production system.** Use fake registration data (HTTP only); the ECS SQLite data is ephemeral and disappears when a task is replaced. EC2 data is stored on the root EBS volume and lost on destroy.

## 0. Prerequisites

Linux/Kali, Terraform >= 1.10, AWS CLI v2 configured with permission to manage EC2, VPC, S3, ECR, ECS, IAM, ALB, CloudWatch and Cloud Map, Docker and Python 3. Check your account and credits first. AWS usage can consume credits or generate charges. Never run apply before reviewing the plan. No NAT gateways, RDS, or paid monitoring are provisioned. Traffic is restricted to your current public IPv4 /32, not open to everyone.

Run everything from this project directory. If Docker is inaccessible, fix Docker permissions first; do not run Terraform as root.

```bash
bash scripts/configure.sh
source .local-env
terraform -chdir=bootstrap init
terraform -chdir=bootstrap validate
terraform -chdir=bootstrap plan -out=bootstrap.tfplan
terraform -chdir=bootstrap apply bootstrap.tfplan
terraform -chdir=bootstrap output
```

The bootstrap root uses local state; keep that state private and backed up until cleanup. It provisions an encrypted, versioned, nonpublic bucket. Every workload root uses an independent S3 key plus native lockfile. Do not commit state, plans, .local-env, or credentials. The local shell's exported region/CIDR will be used by Terraform. If your public IP changes, rerun configure and source, then plan/apply the affected stage.

## Part 1 — One EC2

```bash
bash scripts/init.sh part1-single
terraform -chdir=part1-single plan -out=deploy.tfplan
terraform -chdir=part1-single apply deploy.tfplan
bash scripts/verify.sh part1-single
```

Ubuntu cloud-init installs Python/Node dependencies, writes application files and starts two systemd units. Express calls Flask over localhost. Open the frontend URL and register a fake user, then visit the backend URL with /api. Capture plan/apply, EC2 console and browser screenshots.

When evidence is saved:
```bash
terraform -chdir=part1-single destroy
```

## Part 2 — Separate EC2 instances

```bash
bash scripts/init.sh part2-split
terraform -chdir=part2-split plan -out=deploy.tfplan
terraform -chdir=part2-split apply deploy.tfplan
bash scripts/verify.sh part2-split
```

Two instances run in the custom VPC. The frontend uses the backend private IP. Security groups allow port 5000 from the frontend SG and the viewer CIDR; port 3000 from the viewer. Capture both instances, security groups, successful form and API. Then:
```bash
terraform -chdir=part2-split destroy
```

## Part 3 — ECR, ECS Fargate, ALB

```bash
bash scripts/init.sh ecr
terraform -chdir=ecr plan -out=deploy.tfplan
terraform -chdir=ecr apply deploy.tfplan
bash scripts/push-images.sh
bash scripts/init.sh part3-ecs
terraform -chdir=part3-ecs plan -out=deploy.tfplan
terraform -chdir=part3-ecs apply deploy.tfplan
bash scripts/verify.sh part3-ecs
```

ECR receives the two image builds. Two Fargate services (one task each) use two public subnets with internet access for ECR, controlled security groups, CloudWatch logs, and an ECS task execution role. The public ALB sends /api and /submit to Flask, other routes to Express. Express posts to Flask via private Cloud Map DNS. Both target groups check /health. The UI is accessed using the ALB DNS output. Capture ECR image tags, ECS healthy services, ALB target groups, browser and tests.

Destroy ECS before ECR; this removes ALB, both services, VPC, Cloud Map and log groups. ECR deletion also deletes the pushed images.
```bash
terraform -chdir=part3-ecs destroy
terraform -chdir=ecr destroy
```

## Final cleanup

Confirm each workload state is empty using terraform -chdir=PART state list, and that all destroys succeeded. **Only after all four workload roots are destroyed**, remove the bootstrap bucket:
```bash
terraform -chdir=bootstrap destroy
```
The bootstrap state bucket is force-destroyed including old object versions. Do not delete it while workload states are still needed. Never remove Terraform state files before destroy. Review AWS Billing and EC2/ECS/ECR/ALB/S3/Cloud Map consoles afterward. Existing unrelated resources are not managed by this project.

## Evidence & repository

GitHub repository: https://github.com/shubhamberiwal2006-png/Terraform

All three deployments passed five end-to-end checks each on 21 December 2026 in ap-south-1. Original screenshots and the Word report are provided in the private submission ZIP. Historical URLs no longer serve the application after cleanup. Commit source files and README only; do not publish logs with identifying details, billing screenshots, state, or private inputs.

References:
- https://developer.hashicorp.com/terraform/language/backend/s3
- https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/user-data.html
- https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-load-balancing.html
