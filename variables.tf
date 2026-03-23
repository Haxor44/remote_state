variable "aws_region" {
  description = "AWS region where the S3 bucket and DynamoDB table will be created"
  type        = string
  default     = "us-east-2"
}

variable "s3_bucket_prefix" {
  description = "Prefix for the S3 bucket name (a random suffix is appended automatically)"
  type        = string
  default     = "terraform-state"
}

variable "dynamodb_table_name" {
  description = "Name of the DynamoDB table used for state locking"
  type        = string
  default     = "terraform-state-locks"
}

variable "environment" {
  description = "Environment tag applied to all resources"
  type        = string
  default     = "management"
}
