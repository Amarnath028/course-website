variables:
  S3_BUCKET_NAME: "amar1-unique-learntech-website-bucket-251013-public"
  AWS_DEFAULT_REGION: "us-east-1"

stages:
  - validate
  - plan
  - apply
  - destroy

image:
  name: hashicorp/terraform:latest
  entrypoint:
    - '/usr/bin/env'
    - 'PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin'

before_script:
  - apk add --no-cache aws-cli  # Install AWS CLI using apk
  - aws --version  # Check AWS CLI version
  - terraform --version  # Check Terraform version
  - terraform init  # Initialize Terraform

validate:
  stage: validate
  script:
    - terraform validate

plan:
  stage: plan
  script:
    - terraform plan
  dependencies:
    - validate
  artifacts:
    paths:
      - planfile

apply:
  stage: apply
  script:
    - terraform apply --auto-approve
    - echo "Running pwd"
    - pwd
    - echo "Running ls"
    - ls -al
    - aws s3 cp "web-terraform-key-unique-2025.pem" s3://$S3_BUCKET_NAME/web-terraform-key-unique-2025.pem
  dependencies:
    - plan

destroy:
  stage: destroy
  script:
    - terraform destroy --auto-approve -input=false -no-color
  dependencies:
    - apply
  when: manual
