# Terraform Remote State with S3 & DynamoDB

Configuring Terraform remote state storage using an **S3 bucket** for state files and a **DynamoDB table** for state locking.

## Why Remote State?

By default, Terraform stores state locally in a `terraform.tfstate` file. This creates problems when working in a team:

- **No shared access** — teammates can't see or modify the same state.
- **No locking** — concurrent `terraform apply` runs can corrupt the state file.
- **No encryption at rest** — sensitive values in state are stored in plain text on disk.

Remote state with S3 + DynamoDB solves all three: state is stored centrally, locked during operations, and encrypted at rest.

## Architecture

![Terraform Remote State Architecture](terraform_state_anim_clean_slower.gif)

The architecture works as follows:

1. **Terraform CLI** initiates a `plan` or `apply` operation.
2. The **S3 backend** fetches the current state file from the S3 bucket.
3. **DynamoDB** acquires a lock (using the `LockID` key) to prevent concurrent writes.
4. Terraform performs the requested changes against **AWS resources**.
5. The updated state is written back to **S3**, and the DynamoDB lock is released.

### Resources Created

| Component | Purpose |
|---|---|
| **S3 Bucket** | Stores the `terraform.tfstate` file with versioning and AES-256 encryption |
| **S3 Bucket Versioning** | Preserves every revision of the state file for rollback |
| **S3 Bucket Encryption** | Encrypts state at rest using server-side AES-256 |
| **S3 Public Access Block** | Blocks all public access to the state bucket |
| **DynamoDB Table** | Provides distributed locking via a `LockID` partition key |

## Prerequisites

- [Terraform](https://www.terraform.io/downloads) >= 1.0
- An AWS account with permissions to create S3 buckets and DynamoDB tables
- AWS credentials configured (`~/.aws/credentials` or environment variables)

## Step-by-Step Setup

### Step 1 — Clone the Repository

```bash
git clone https://github.com/<your-username>/remote_state.git
cd remote_state
```

### Step 2 — Configure Variables (Optional)

Edit `variables.tf` or create a `terraform.tfvars` file to override defaults:

```hcl
aws_region          = "us-east-2"
s3_bucket_prefix    = "my-project-state"
dynamodb_table_name = "my-project-locks"
environment         = "production"
```

### Step 3 — Initialize Terraform

```bash
terraform init
```

This downloads the AWS provider and prepares the working directory.

### Step 4 — Preview the Infrastructure

```bash
terraform plan
```

Review the resources that Terraform will create:
- 1 S3 bucket (with versioning, encryption, and public access block)
- 1 DynamoDB table

### Step 5 — Deploy the Remote State Infrastructure

```bash
terraform apply
```

Type `yes` when prompted. Terraform will output the bucket name and DynamoDB table name.

### Step 6 — Configure the Backend in Your Project

Now that the S3 bucket and DynamoDB table exist, add the following `backend` block to the Terraform project that should use remote state:

```hcl
terraform {
  backend "s3" {
    bucket         = "<BUCKET_NAME_FROM_OUTPUT>"
    key            = "global/s3/terraform.tfstate"
    region         = "us-east-2"
    dynamodb_table = "terraform-state-locks"
    encrypt        = true
  }
}
```

Replace `<BUCKET_NAME_FROM_OUTPUT>` with the `s3_bucket_name` output from Step 5.

### Step 7 — Migrate Existing State (If Applicable)

If your project already has local state, re-initialize to migrate it to S3:

```bash
terraform init
```

Terraform will detect the new backend and ask:

```
Do you want to copy existing state to the new backend?
```

Type `yes` to migrate your local state to S3.

## Outputs

After `terraform apply`, the following values are displayed:

- `s3_bucket_name` — The name of the S3 bucket storing state files
- `s3_bucket_arn` — The ARN of the S3 bucket
- `dynamodb_table_name` — The name of the DynamoDB lock table
- `dynamodb_table_arn` — The ARN of the DynamoDB table

## Configuration Reference

All configurable values are defined in `variables.tf`:

- `aws_region` — AWS region (default: `us-east-2`)
- `s3_bucket_prefix` — Prefix for the bucket name; a random suffix is appended (default: `terraform-state`)
- `dynamodb_table_name` — Name of the lock table (default: `terraform-state-locks`)
- `environment` — Environment tag for all resources (default: `management`)

## Clean Up

> **Warning:** The S3 bucket has `prevent_destroy = true`. To destroy it, first remove the lifecycle rule from `main.tf`, then run:

```bash
# Empty the bucket (required before deletion)
aws s3 rm s3://<BUCKET_NAME> --recursive

# Destroy all resources
terraform destroy
```
