# Terraform 구성 - MCP 서버 인프라
terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# AWS Provider 설정
provider "aws" {
  region = var.aws_region
}

# 기본 VPC 데이터 소스
data "aws_vpc" "default" {
  default = true
}

# Ubuntu 22.04 LTS AMI 데이터 소스
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# EC2 키페어
resource "aws_key_pair" "mcp_server" {
  key_name   = var.key_name
  public_key = file(var.public_key_path)
  
  tags = {
    Name        = var.key_name
    Project     = var.project_name
    Environment = var.environment
  }
}

# 보안 그룹
resource "aws_security_group" "mcp_server" {
  name        = var.security_group_name
  description = "Security group for MCP Outsourcing Server"
  vpc_id      = data.aws_vpc.default.id

  # SSH
  ingress {
    description = "SSH from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # HTTP
  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # HTTPS
  ingress {
    description = "HTTPS from anywhere"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # 모든 아웃바운드 트래픽 허용
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = var.security_group_name
    Project     = var.project_name
    Environment = var.environment
  }
}

# User Data 템플릿 (templatefile 함수 사용)
locals {
  user_data = templatefile("${path.module}/user_data.sh", {
    project_name = var.project_name
  })
}

# EC2 인스턴스
resource "aws_instance" "mcp_server" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.instance_type
  key_name      = aws_key_pair.mcp_server.key_name
  
  vpc_security_group_ids = [aws_security_group.mcp_server.id]
  
  # User Data 스크립트
  user_data = local.user_data
  
  # 루트 볼륨 설정
  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size
    encrypted   = true
    
    tags = {
      Name        = "${var.project_name}-root"
      Project     = var.project_name
      Environment = var.environment
    }
  }
  
  tags = {
    Name        = var.instance_name
    Project     = var.project_name
    Environment = var.environment
  }
  
  # 인스턴스 종료 시 볼륨도 삭제
  lifecycle {
    create_before_destroy = false
  }
}

# Elastic IP (옵션)
resource "aws_eip" "mcp_server" {
  count    = var.use_elastic_ip ? 1 : 0
  instance = aws_instance.mcp_server.id
  domain   = "vpc"
  
  tags = {
    Name        = "${var.project_name}-eip"
    Project     = var.project_name
    Environment = var.environment
  }
}

# S3 버킷 (Terraform 상태 저장용 - 옵션)
resource "aws_s3_bucket" "terraform_state" {
  count  = var.create_state_bucket ? 1 : 0
  bucket = "${var.project_name}-terraform-state-${var.environment}"
  
  tags = {
    Name        = "${var.project_name}-terraform-state"
    Project     = var.project_name
    Environment = var.environment
  }
}

# S3 버킷 버전 관리
resource "aws_s3_bucket_versioning" "terraform_state" {
  count  = var.create_state_bucket ? 1 : 0
  bucket = aws_s3_bucket.terraform_state[0].id
  
  versioning_configuration {
    status = "Enabled"
  }
}

# S3 버킷 암호화
resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state" {
  count  = var.create_state_bucket ? 1 : 0
  bucket = aws_s3_bucket.terraform_state[0].id
  
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# DynamoDB 테이블 (Terraform 상태 잠금용 - 옵션)
resource "aws_dynamodb_table" "terraform_locks" {
  count        = var.create_state_bucket ? 1 : 0
  name         = "${var.project_name}-terraform-locks-${var.environment}"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"
  
  attribute {
    name = "LockID"
    type = "S"
  }
  
  tags = {
    Name        = "${var.project_name}-terraform-locks"
    Project     = var.project_name
    Environment = var.environment
  }
}