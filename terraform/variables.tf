# 변수 정의

variable "project_name" {
  description = "프로젝트 이름"
  type        = string
  default     = "demodev-mcp"
}

variable "environment" {
  description = "환경 (production, staging, development)"
  type        = string
  default     = "production"
}

variable "aws_region" {
  description = "AWS 리전"
  type        = string
  default     = "ap-northeast-2"
}

# EC2 관련 변수
variable "instance_type" {
  description = "EC2 인스턴스 타입"
  type        = string
  default     = "t2.micro"
}

variable "instance_name" {
  description = "EC2 인스턴스 이름"
  type        = string
  default     = "MCPServer"
}

variable "root_volume_size" {
  description = "루트 볼륨 크기 (GB)"
  type        = number
  default     = 20
}

# 키페어 관련 변수
variable "key_name" {
  description = "EC2 키페어 이름"
  type        = string
  default     = "mcp-server-key"
}

variable "public_key_path" {
  description = "퍼블릭 키 파일 경로"
  type        = string
  default     = "~/.ssh/mcp-server-key.pub"
}

# 보안 그룹 관련 변수
variable "security_group_name" {
  description = "보안 그룹 이름"
  type        = string
  default     = "mcp-server-sg"
}

# Elastic IP 관련 변수
variable "use_elastic_ip" {
  description = "Elastic IP 사용 여부"
  type        = bool
  default     = true
}

# Terraform 상태 관리 관련 변수
variable "create_state_bucket" {
  description = "Terraform 상태 저장용 S3 버킷 생성 여부"
  type        = bool
  default     = false
}

# SSH 접근 IP 제한 (보안 강화용)
variable "ssh_allowed_ips" {
  description = "SSH 접근을 허용할 IP 주소 목록"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # 프로덕션에서는 특정 IP로 제한 권장
}

# 태그 관련 변수
variable "additional_tags" {
  description = "추가 태그"
  type        = map(string)
  default     = {}
}
