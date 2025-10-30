terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 4.0"
    }
  }
  required_version = ">= 1.3"
}

provider "aws" {
  region = "us-east-1"
}

resource "tls_private_key" "ssh_key" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "local_file" "private_key" {
  filename        = "${path.module}/web-terraform-key-unique-2025.pem"
  content         = tls_private_key.ssh_key.private_key_pem
  file_permission = "0400"
}

resource "aws_key_pair" "deployer" {
  key_name   = "web-terraform-key-unique-2025"
  public_key = tls_private_key.ssh_key.public_key_openssh
}

resource "aws_iam_role" "s3_read" {
  name = "ec2-s3-read-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action = "sts:AssumeRole",
      Effect = "Allow",
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "s3_read_attach" {
  role       = aws_iam_role.s3_read.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess"
}

resource "aws_iam_instance_profile" "web_profile" {
  name = "ec2-s3-read-profile"
  role = aws_iam_role.s3_read.name
}

resource "aws_s3_bucket" "website_bucket" {
  bucket = "amar1-unique-learntech-website-bucket-251013-public"
}

resource "aws_s3_bucket_public_access_block" "public_block" {
  bucket                  = aws_s3_bucket.website_bucket.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_website_configuration" "website" {
  bucket = aws_s3_bucket.website_bucket.id

  index_document {
    suffix = "index.html"
  }

  error_document {
    key = "error.html"
  }
}

/*
Important:
Ensure your IAM user has these permissions:
 - s3:PutBucketPolicy
 - s3:PutPublicAccessBlock
 - s3:GetBucketPublicAccessBlock
to manage public access blocks from Terraform.
*/

resource "aws_s3_bucket_policy" "bucket_policy" {
  bucket = aws_s3_bucket.website_bucket.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect    = "Allow",
        Principal = "*",
        Action    = ["s3:GetObject"],
        Resource  = "${aws_s3_bucket.website_bucket.arn}/*"
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.public_block]
}

resource "aws_s3_bucket_object" "website_files" {
  for_each = {
    "index.html"  = "${path.module}/website/index.html",
    "mern.html"   = "${path.module}/website/mern.html",
    "marn.html"   = "${path.module}/website/marn.html",
    "aws.html"    = "${path.module}/website/aws.html",
    "devops.html" = "${path.module}/website/devops.html",
    "java.html"   = "${path.module}/website/java.html",
    "python.html" = "${path.module}/website/python.html",
    "signup.html" = "${path.module}/website/signup.html",
    "about.html"  = "${path.module}/website/about.html",
    "login.html"  = "${path.module}/website/login.html",
    "details.html"  = "${path.module}/website/details.html",
    "style.css"   = "${path.module}/website/style.css"
  }

  bucket       = aws_s3_bucket.website_bucket.id
  key          = each.key
  source       = each.value
  content_type = lookup({
    html = "text/html",
    css  = "text/css",
  }, split(".", each.key)[1], "text/plain")
}

resource "aws_security_group" "web_sg" {
  name        = "web-sg"
  description = "Allow HTTP and SSH traffic"

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "webserver" {
  ami                  = "ami-091d7d61336a4c68f"
  instance_type        = "t3.micro"
  key_name             = aws_key_pair.deployer.key_name
  security_groups      = [aws_security_group.web_sg.name]
  iam_instance_profile = aws_iam_instance_profile.web_profile.name

  depends_on = [aws_s3_bucket_object.website_files]

  user_data = <<-EOF
    #!/bin/bash
    yum update -y
    yum install -y httpd aws-cli
    systemctl enable httpd
    systemctl start httpd

    S3_BUCKET="${aws_s3_bucket.website_bucket.bucket}"

    aws s3 cp s3://$S3_BUCKET/index.html /var/www/html/index.html
    aws s3 cp s3://$S3_BUCKET/mern.html /var/www/html/mern.html
    aws s3 cp s3://$S3_BUCKET/marn.html /var/www/html/marn.html
    aws s3 cp s3://$S3_BUCKET/aws.html /var/www/html/aws.html
    aws s3 cp s3://$S3_BUCKET/devops.html /var/www/html/devops.html
    aws s3 cp s3://$S3_BUCKET/java.html /var/www/html/java.html
    aws s3 cp s3://$S3_BUCKET/python.html /var/www/html/python.html
    aws s3 cp s3://$S3_BUCKET/signup.html /var/www/html/signup.html
    aws s3 cp s3://$S3_BUCKET/about.html /var/www/html/about.html
    aws s3 cp s3://$S3_BUCKET/login.html /var/www/html/login.html
    aws s3 cp s3://$S3_BUCKET/details.html /var/www/html/details.html
    aws s3 cp s3://$S3_BUCKET/style.css /var/www/html/style.css
  EOF

  tags = {
    Name = "CourseWebsiteServer"
  }
}

output "instance_public_ip" {
  value = aws_instance.webserver.public_ip
}

output "private_key_pem" {
  value     = local_file.private_key.content
  sensitive = true
}
