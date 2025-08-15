# 출력 값 정의

output "instance_id" {
  description = "EC2 인스턴스 ID"
  value       = aws_instance.mcp_server.id
}

output "public_ip" {
  description = "EC2 인스턴스 퍼블릭 IP"
  value       = var.use_elastic_ip ? aws_eip.mcp_server[0].public_ip : aws_instance.mcp_server.public_ip
}

output "public_dns" {
  description = "EC2 인스턴스 퍼블릭 DNS"
  value       = aws_instance.mcp_server.public_dns
}

output "security_group_id" {
  description = "보안 그룹 ID"
  value       = aws_security_group.mcp_server.id
}

output "ssh_connection_command" {
  description = "SSH 접속 명령어"
  value       = "ssh -i ~/.ssh/${var.key_name} ubuntu@${var.use_elastic_ip ? aws_eip.mcp_server[0].public_ip : aws_instance.mcp_server.public_ip}"
  sensitive   = false
}

output "cloudflare_dns_record" {
  description = "Cloudflare DNS 설정 정보"
  value       = "A 레코드: mcp.demodev.io → ${var.use_elastic_ip ? aws_eip.mcp_server[0].public_ip : aws_instance.mcp_server.public_ip}"
}

output "health_check_url" {
  description = "헬스 체크 URL"
  value       = "http://${var.use_elastic_ip ? aws_eip.mcp_server[0].public_ip : aws_instance.mcp_server.public_ip}/health"
}

# Terraform 상태 관리 출력 (S3 버킷 생성 시)
output "terraform_state_bucket" {
  description = "Terraform 상태 저장 S3 버킷"
  value       = var.create_state_bucket ? aws_s3_bucket.terraform_state[0].id : "Not created"
}

output "terraform_locks_table" {
  description = "Terraform 상태 잠금 DynamoDB 테이블"
  value       = var.create_state_bucket ? aws_dynamodb_table.terraform_locks[0].name : "Not created"
}

# 프로젝트 정보
output "project_info" {
  description = "프로젝트 정보"
  value = {
    name        = var.project_name
    environment = var.environment
    region      = var.aws_region
  }
}