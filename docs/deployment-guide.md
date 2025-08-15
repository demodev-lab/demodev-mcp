# AWS EC2 배포 가이드

이 문서는 MCP Outsourcing Server를 AWS EC2에 배포하는 방법을 설명합니다.

## 목차

1. [사전 준비 사항](#사전-준비-사항)
2. [AWS CLI 설치 및 설정](#aws-cli-설치-및-설정)
3. [EC2 인스턴스 배포](#ec2-인스턴스-배포)
4. [프로젝트 배포](#프로젝트-배포)
5. [GitHub Actions 설정](#github-actions-설정)
6. [운영 및 모니터링](#운영-및-모니터링)
7. [문제 해결](#문제-해결)

## 사전 준비 사항

### 필수 요구사항

- AWS 계정
- AWS CLI 설치
- Terraform (v1.0 이상) - 인프라 관리용
- Git
- Notion Integration 토큰
- Cloudflare 계정 (SSL 인증서용)

### 환경 변수

`.env` 파일에 다음 환경 변수가 필요합니다:

```env
NOTION_TOKEN=your_notion_integration_token
NOTION_DATABASE_ID=your_notion_database_id
```

## AWS CLI 및 Terraform 설치

### 1. AWS CLI 설치

```bash
# macOS
brew install awscli

# Linux
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

# Windows
# https://awscli.amazonaws.com/AWSCLIV2.msi 다운로드 및 설치
```

### 2. Terraform 설치

```bash
# macOS
brew install terraform

# Linux
wget -O- https://apt.releases.hashicorp.com/gpg | gpg --dearmor | sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform

# Windows
# https://www.terraform.io/downloads 에서 다운로드
```

### 3. AWS 자격 증명 설정

```bash
aws configure
# AWS Access Key ID 입력
# AWS Secret Access Key 입력
# Default region: ap-northeast-2 (서울)
# Default output format: json
```

## EC2 인스턴스 배포

### 방법 1: Terraform 사용 (권장)

Terraform을 사용하면 인프라를 코드로 관리할 수 있습니다:

```bash
# 전체 설정 (인프라 생성 + 프로젝트 배포)
./terraform/deploy.sh setup

# 개별 명령어
./terraform/deploy.sh init     # Terraform 초기화
./terraform/deploy.sh plan     # 변경사항 미리보기
./terraform/deploy.sh apply    # 인프라 생성/업데이트
./terraform/deploy.sh deploy   # 애플리케이션 코드 배포
./terraform/deploy.sh destroy  # 모든 리소스 삭제
./terraform/deploy.sh status   # 현재 상태 확인
./terraform/deploy.sh ssh      # EC2 인스턴스 SSH 접속
```

### 방법 2: 수동 배포 (AWS CLI)

AWS CLI를 사용한 수동 배포는 권장하지 않습니다. Terraform 사용을 강력히 권장합니다.

#### 1. EC2 인스턴스 생성

```bash
# 키페어 생성
aws ec2 create-key-pair \
    --key-name mcp-server-key \
    --query 'KeyMaterial' \
    --output text > mcp-server-key.pem

chmod 400 mcp-server-key.pem

# 보안 그룹 생성
aws ec2 create-security-group \
    --group-name mcp-server-sg \
    --description "Security group for MCP Server"

# 보안 규칙 추가
aws ec2 authorize-security-group-ingress \
    --group-name mcp-server-sg \
    --protocol tcp --port 22 --cidr 0.0.0.0/0

aws ec2 authorize-security-group-ingress \
    --group-name mcp-server-sg \
    --protocol tcp --port 80 --cidr 0.0.0.0/0

aws ec2 authorize-security-group-ingress \
    --group-name mcp-server-sg \
    --protocol tcp --port 443 --cidr 0.0.0.0/0

# 인스턴스 생성
aws ec2 run-instances \
    --image-id ami-0c76bd4bd302b3a75 \
    --instance-type t2.micro \
    --key-name mcp-server-key \
    --security-groups mcp-server-sg \
    --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=MCPServer}]'
```

#### 2. 프로젝트 파일 업로드

```bash
# EC2 퍼블릭 IP 확인
EC2_IP=$(aws ec2 describe-instances \
    --filters "Name=tag:Name,Values=MCPServer" \
    --query 'Reservations[0].Instances[0].PublicIpAddress' \
    --output text)

# 파일 업로드
scp -i mcp-server-key.pem -r . ubuntu@$EC2_IP:/home/ubuntu/demodev-mcp

# SSH 접속
ssh -i mcp-server-key.pem ubuntu@$EC2_IP
```

#### 3. 서버 설정

```bash
# EC2 서버에서 실행
cd /home/ubuntu/demodev-mcp
bash deploy/setup_ec2.sh
```

## 프로젝트 배포

### 기존 인스턴스에 업데이트 배포

```bash
# Terraform을 사용한 코드 배포
./terraform/deploy.sh deploy

# SSH 접속
./terraform/deploy.sh ssh
```

### 환경 변수 설정

EC2 서버에 SSH 접속 후:

```bash
cd /home/ubuntu/demodev-mcp
nano .env

# 다음 내용 입력:
NOTION_TOKEN=your_actual_token
NOTION_DATABASE_ID=your_actual_database_id
```

### SSL 인증서 설정

1. Cloudflare에서 Origin Certificate 생성
2. EC2 서버에 인증서 복사:

```bash
# 인증서 파일 생성
sudo nano /etc/nginx/ssl/cloudflare.crt
# 인증서 내용 붙여넣기

sudo nano /etc/nginx/ssl/cloudflare.key
# 개인 키 내용 붙여넣기

# 권한 설정
sudo chmod 644 /etc/nginx/ssl/cloudflare.crt
sudo chmod 600 /etc/nginx/ssl/cloudflare.key
```

3. Cloudflare DNS 설정:
   - Type: A
   - Name: mcp
   - Content: EC2 퍼블릭 IP
   - Proxy status: Proxied (주황색 구름)

## GitHub Actions 설정

### 1. GitHub Secrets 설정

Repository Settings > Secrets and variables > Actions에서 추가:

- `AWS_ACCESS_KEY_ID`: AWS 액세스 키
- `AWS_SECRET_ACCESS_KEY`: AWS 시크릿 키
- `EC2_SSH_KEY`: EC2 키페어 내용 (mcp-server-key.pem 파일 내용)

### 2. 자동 배포 활성화

main 브랜치에 푸시하면 자동으로 배포됩니다:

```bash
git add .
git commit -m "feat: update feature"
git push origin main
```

## 운영 및 모니터링

### 서비스 관리

```bash
# 서비스 상태 확인
ssh -i mcp-server-key.pem ubuntu@$EC2_IP 'sudo systemctl status mcp-server'

# 서비스 재시작
ssh -i mcp-server-key.pem ubuntu@$EC2_IP 'sudo systemctl restart mcp-server'

# 서비스 중지/시작
ssh -i mcp-server-key.pem ubuntu@$EC2_IP 'sudo systemctl stop mcp-server'
ssh -i mcp-server-key.pem ubuntu@$EC2_IP 'sudo systemctl start mcp-server'
```

### 로그 확인

```bash
# 실시간 로그
ssh -i mcp-server-key.pem ubuntu@$EC2_IP 'sudo journalctl -u mcp-server -f'

# 최근 100줄 로그
ssh -i mcp-server-key.pem ubuntu@$EC2_IP 'sudo journalctl -u mcp-server -n 100'

# Nginx 액세스 로그
ssh -i mcp-server-key.pem ubuntu@$EC2_IP 'sudo tail -f /var/log/nginx/mcp.access.log'

# Nginx 에러 로그
ssh -i mcp-server-key.pem ubuntu@$EC2_IP 'sudo tail -f /var/log/nginx/mcp.error.log'
```

### 헬스 체크

```bash
# HTTP 헬스 체크
curl http://$EC2_IP/health

# HTTPS 헬스 체크 (도메인 설정 후)
curl https://mcp.demodev.io/health
```

## 문제 해결

### 1. SSH 연결 실패

```bash
# 키 파일 권한 확인
chmod 400 mcp-server-key.pem

# 보안 그룹 확인
aws ec2 describe-security-groups --group-names mcp-server-sg
```

### 2. 서비스 시작 실패

```bash
# 서비스 파일 확인
sudo systemctl status mcp-server -l

# Python 환경 확인
cd /home/ubuntu/demodev-mcp
uv sync

# 환경 변수 확인
cat .env
```

### 3. Nginx 설정 오류

```bash
# 설정 테스트
sudo nginx -t

# 설정 다시 로드
sudo systemctl reload nginx
```

### 4. UV 패키지 매니저 문제

```bash
# UV 재설치
curl -LsSf https://astral.sh/uv/install.sh | sh
source $HOME/.local/bin/env

# PATH 확인
echo $PATH
```

## Terraform 고급 설정

### 팀 협업을 위한 원격 상태 관리

Terraform 상태를 S3에 저장하여 팀원들과 공유:

```bash
# 1. terraform.tfvars에서 create_state_bucket = true 설정
# 2. terraform apply 실행하여 S3 버킷 생성
# 3. backend.tf 파일 생성
# 4. terraform init -migrate-state 실행
```

### 환경별 구성

개발/스테이징/프로덕션 환경 분리:

```bash
# 환경별 변수 파일 사용
terraform apply -var-file="environments/dev.tfvars"
terraform apply -var-file="environments/staging.tfvars"
terraform apply -var-file="environments/prod.tfvars"
```

### Terraform 모듈화

재사용 가능한 모듈로 구성:

```hcl
module "ec2_instance" {
  source = "./modules/ec2"
  
  instance_type = var.instance_type
  environment   = var.environment
}
```

## 비용 관리

### EC2 인스턴스 종료

사용하지 않을 때는 인스턴스를 종료하여 비용을 절감할 수 있습니다:

```bash
# Terraform으로 인프라 삭제
./terraform/deploy.sh destroy

# 또는 AWS 콘솔에서 직접 관리
# 인스턴스 중지 (데이터 유지)
aws ec2 stop-instances --instance-ids i-xxxxx

# 인스턴스 시작
aws ec2 start-instances --instance-ids i-xxxxx
```

### 프리티어 한도

- t2.micro: 월 750시간 무료
- EBS 스토리지: 30GB까지 무료
- 데이터 전송: 월 15GB까지 무료

## 보안 권장사항

1. **정기적인 시스템 업데이트**

   ```bash
   sudo apt update && sudo apt upgrade -y
   ```

2. **방화벽 설정 확인**

   ```bash
   sudo ufw status
   ```

3. **SSH 키 안전 관리**

   - 키 파일을 안전한 곳에 보관
   - 절대 Git에 커밋하지 않음

4. **환경 변수 보호**

   - .env 파일을 Git에 커밋하지 않음
   - AWS Secrets Manager 사용 고려

5. **정기적인 백업**
   - EC2 스냅샷 생성
   - 데이터베이스 백업
