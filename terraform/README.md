# Terraform 인프라 구성

이 디렉토리는 MCP 서버를 AWS EC2에 배포하기 위한 Terraform 구성을 포함합니다.

## 사전 요구사항

1. **Terraform 설치**
   ```bash
   # macOS
   brew install terraform
   
   # 또는 공식 사이트에서 다운로드
   # https://www.terraform.io/downloads
   ```

2. **AWS CLI 설치 및 설정**
   ```bash
   # AWS CLI 설치
   brew install awscli
   
   # AWS 자격 증명 설정
   aws configure
   ```

3. **SSH 키페어 생성** (자동으로 생성됨)
   ```bash
   ssh-keygen -t rsa -b 4096 -f ~/.ssh/mcp-server-key
   ```

## 빠른 시작

### 1. 전체 설정 (권장)
```bash
# 인프라 생성 + 프로젝트 배포
./terraform/deploy.sh setup
```

### 2. 단계별 설정
```bash
# 1. Terraform 초기화
./terraform/deploy.sh init

# 2. 실행 계획 확인
./terraform/deploy.sh plan

# 3. 인프라 생성
./terraform/deploy.sh apply

# 4. 프로젝트 코드 배포
./terraform/deploy.sh deploy
```

## 주요 명령어

| 명령어 | 설명 |
|--------|------|
| `./terraform/deploy.sh init` | Terraform 초기화 |
| `./terraform/deploy.sh plan` | 변경사항 미리보기 |
| `./terraform/deploy.sh apply` | 인프라 생성/업데이트 |
| `./terraform/deploy.sh deploy` | 애플리케이션 코드 배포 |
| `./terraform/deploy.sh setup` | 전체 설정 (init + apply + deploy) |
| `./terraform/deploy.sh destroy` | 모든 리소스 삭제 |
| `./terraform/deploy.sh status` | 현재 상태 확인 |
| `./terraform/deploy.sh ssh` | EC2 인스턴스 SSH 접속 |
| `./terraform/deploy.sh output` | Terraform 출력값 표시 |

## 구성 파일 설명

### 핵심 파일
- `main.tf` - 메인 인프라 구성 (EC2, 보안그룹, 네트워크)
- `variables.tf` - 변수 정의
- `outputs.tf` - 출력 값 정의
- `terraform.tfvars.example` - 변수 값 예제 (복사하여 사용)

### 배포 관련
- `deploy.sh` - Terraform 배포 자동화 스크립트
- `user_data.sh` - EC2 인스턴스 초기화 스크립트

### 옵션 파일
- `backend.tf.example` - S3 백엔드 설정 예제 (팀 협업용)

## 커스터마이징

### 1. 변수 설정
`terraform.tfvars` 파일을 생성하여 기본값 변경:

```hcl
# terraform.tfvars
instance_type = "t2.micro"
aws_region    = "ap-northeast-2"
environment   = "production"
```

### 2. SSH 접근 제한
프로덕션 환경에서는 특정 IP만 SSH 접근 허용:

```hcl
# terraform.tfvars
ssh_allowed_ips = ["YOUR_IP/32"]  # 예: ["1.2.3.4/32"]
```

### 3. Elastic IP 사용
고정 IP가 필요한 경우:

```hcl
# terraform.tfvars
use_elastic_ip = true
```

## 생성되는 AWS 리소스

- **EC2 인스턴스** (t2.micro)
  - Ubuntu 22.04 LTS
  - 20GB EBS 볼륨 (암호화)
  
- **보안 그룹**
  - SSH (22번 포트)
  - HTTP (80번 포트)
  - HTTPS (443번 포트)
  
- **키페어**
  - SSH 접속용 키페어
  
- **Elastic IP** (옵션)
  - 고정 공인 IP

## 비용 예상

프리티어 기준:
- EC2 t2.micro: 월 750시간 무료
- EBS 스토리지: 30GB까지 무료
- 데이터 전송: 월 15GB까지 무료
- Elastic IP: 실행 중인 인스턴스에 연결 시 무료

## 문제 해결

### Terraform 상태 파일 손실
```bash
# 기존 리소스 import
terraform import aws_instance.mcp_server i-xxxxx
```

### SSH 접속 실패
```bash
# 키 권한 확인
chmod 400 ~/.ssh/mcp-server-key

# 보안 그룹 확인
aws ec2 describe-security-groups --group-ids sg-xxxxx
```

### 배포 실패
```bash
# 수동으로 SSH 접속 후 로그 확인
ssh -i ~/.ssh/mcp-server-key ubuntu@PUBLIC_IP
sudo journalctl -u mcp-server -f
```

## 팀 협업 설정

### S3 백엔드 설정 (권장)
1. `terraform.tfvars`에서 `create_state_bucket = true` 설정
2. `terraform apply` 실행하여 S3 버킷 생성
3. `backend.tf.example`을 `backend.tf`로 복사
4. 버킷 이름 수정 후 `terraform init -migrate-state` 실행

## 보안 고려사항

1. **SSH 키 관리**
   - 프라이빗 키는 절대 커밋하지 않음
   - 안전한 곳에 백업 보관

2. **보안 그룹**
   - 프로덕션에서는 SSH를 특정 IP로 제한
   - 불필요한 포트는 차단

3. **IAM 권한**
   - 최소 권한 원칙 적용
   - MFA 사용 권장

## AWS CLI에서 마이그레이션

기존 AWS CLI 스크립트에서 Terraform으로 마이그레이션:

1. 기존 리소스 확인
2. Terraform 구성 작성
3. `terraform import`로 기존 리소스 가져오기
4. `terraform plan`으로 차이점 확인
5. 필요시 구성 조정

## 지원

문제가 있거나 도움이 필요한 경우:
- 프로젝트 이슈 트래커 확인
- 배포 가이드 문서 참조: `../docs/deployment-guide.md`