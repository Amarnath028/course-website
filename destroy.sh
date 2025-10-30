#!/bin/bash

# Exit on any failure
set -e

echo "Starting Terraform destroy..."

# Destroy all Terraform-managed resources
terraform destroy --auto-approve

echo "Terraform destroy completed."

# Remove the S3 bucket manually, including all objects, in case bucket object deletion is protected or misordered
aws s3 rm s3://am-unique-learntech-website-bucket-251013-public --recursive || true
aws s3api delete-bucket --bucket am-unique-learntech-website-bucket-251013-public --region us-east-1 || true

# Delete EC2 key-pair (if not destroyed by Terraform or not managed previously)
aws ec2 delete-key-pair --key-name web-terraform-key-unique-2025 --region us-east-1 || true

# Delete IAM role policy attachment (if not destroyed)
aws iam detach-role-policy --role-name ec2-s3-read-role --policy-arn arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess || true

# Delete IAM role
aws iam delete-role --role-name ec2-s3-read-role || true

# Delete IAM instance profile
aws iam delete-instance-profile --instance-profile-name ec2-s3-read-profile || true

echo "Successfully deleted remaining AWS resources."

