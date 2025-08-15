#!/bin/bash

# Terraform을 사용한 EC2 배포 스크립트
# 사용법: bash terraform/deploy.sh [command]

set -e  # 에러 발생 시 스크립트 중단

# ========================
# 설정 변수
# ========================
PROJECT_NAME="demodev-mcp"
TERRAFORM_DIR="terraform"
KEY_NAME="mcp-server-key"
SSH_KEY_PATH="$HOME/.ssh/${KEY_NAME}"

# ========================
# 색상 출력 함수
# ========================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

# ========================
# Terraform 체크
# ========================
check_terraform() {
    if ! command -v terraform &> /dev/null; then
        log_error "Terraform이 설치되어 있지 않습니다."
        log_info "설치 방법: brew install terraform (macOS) 또는 https://www.terraform.io/downloads"
        exit 1
    fi

    # AWS 자격 증명 확인
    if ! aws sts get-caller-identity &> /dev/null; then
        log_error "AWS 자격 증명이 설정되어 있지 않습니다."
        log_info "aws configure 명령을 실행하여 설정해주세요."
        exit 1
    fi

    log_info "Terraform 및 AWS 설정 확인 완료"
}

# ========================
# SSH 키페어 생성
# ========================
setup_ssh_key() {
    if [ ! -f "${SSH_KEY_PATH}" ]; then
        log_info "SSH 키페어 생성 중..."
        ssh-keygen -t rsa -b 4096 -f "${SSH_KEY_PATH}" -N "" -C "${KEY_NAME}"
        log_info "SSH 키페어가 생성되었습니다: ${SSH_KEY_PATH}"
    else
        log_info "SSH 키페어가 이미 존재합니다: ${SSH_KEY_PATH}"
    fi
}

# ========================
# Terraform 초기화
# ========================
terraform_init() {
    log_info "Terraform 초기화 중..."
    cd "$TERRAFORM_DIR"

    # terraform.tfvars 파일 생성 (없는 경우)
    if [ ! -f "terraform.tfvars" ]; then
        log_info "terraform.tfvars 파일 생성 중..."
        cp terraform.tfvars.example terraform.tfvars
        log_warn "terraform.tfvars 파일이 생성되었습니다. 필요시 수정하세요."
    fi

    terraform init
    cd ..
    log_info "Terraform 초기화 완료"
}

# ========================
# Terraform 계획
# ========================
terraform_plan() {
    log_info "Terraform 실행 계획 확인 중..."
    cd "$TERRAFORM_DIR"
    terraform plan -out=tfplan
    cd ..
    log_info "실행 계획이 tfplan 파일에 저장되었습니다."
}

# ========================
# Terraform 적용
# ========================
terraform_apply() {
    log_info "Terraform 구성 적용 중..."
    cd "$TERRAFORM_DIR"

    if [ -f "tfplan" ]; then
        terraform apply tfplan
    else
        terraform apply -auto-approve
    fi

    # 출력 값 저장
    terraform output -json > outputs.json

    # 중요 정보 표시
    PUBLIC_IP=$(terraform output -raw public_ip)
    INSTANCE_ID=$(terraform output -raw instance_id)

    log_info "=========================================="
    log_info "배포 완료!"
    log_info "Instance ID: $INSTANCE_ID"
    log_info "Public IP: $PUBLIC_IP"
    log_info "SSH 접속: ssh -i ${SSH_KEY_PATH} ubuntu@$PUBLIC_IP"
    log_info "=========================================="

    cd ..
}

# ========================
# 프로젝트 배포
# ========================
deploy_project() {
    cd "$TERRAFORM_DIR"
    PUBLIC_IP=$(terraform output -raw public_ip)
    cd ..

    if [ -z "$PUBLIC_IP" ]; then
        log_error "퍼블릭 IP를 가져올 수 없습니다. 먼저 'apply' 명령을 실행하세요."
        exit 1
    fi

    log_info "프로젝트 파일 배포 중..."

    # SSH 연결 대기
    log_info "SSH 연결 대기 중 (최대 60초)..."
    for i in {1..12}; do
        if ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 -i "${SSH_KEY_PATH}" ubuntu@"$PUBLIC_IP" "echo 'SSH 연결 성공'" &> /dev/null; then
            break
        fi
        sleep 5
    done

    # rsync로 파일 복사
    log_info "파일 업로드 중..."
    rsync -avz --exclude='.git' \
        --exclude='__pycache__' \
        --exclude='*.pyc' \
        --exclude='.venv/' \
        --exclude='terraform/' \
        --exclude='*.pem' \
        --exclude='connection-info.txt' \
        -e "ssh -i ${SSH_KEY_PATH} -o StrictHostKeyChecking=no" \
        . ubuntu@"$PUBLIC_IP":/home/ubuntu/"$PROJECT_NAME"

    # 원격으로 설정 스크립트 실행
    log_info "EC2 인스턴스 설정 중..."
    ssh -i "${SSH_KEY_PATH}" -o StrictHostKeyChecking=no ubuntu@"$PUBLIC_IP" \
        "cd /home/ubuntu/$PROJECT_NAME && bash deploy/setup_ec2.sh"

    log_info "배포 완료!"
}

# ========================
# Terraform 제거
# ========================
terraform_destroy() {
    log_warn "모든 리소스를 삭제합니다!"
    read -p "정말로 삭제하시겠습니까? (yes/no): " confirm

    if [ "$confirm" = "yes" ]; then
        cd "$TERRAFORM_DIR"
        terraform destroy -auto-approve
        cd ..
        log_info "모든 리소스가 삭제되었습니다."
    else
        log_info "삭제가 취소되었습니다."
    fi
}

# ========================
# 상태 확인
# ========================
check_status() {
    cd "$TERRAFORM_DIR"

    if terraform state list &> /dev/null; then
        log_info "현재 배포된 리소스:"
        terraform state list

        echo ""
        log_info "인스턴스 정보:"
        terraform output

        # 헬스 체크
        PUBLIC_IP=$(terraform output -raw public_ip 2>/dev/null || echo "")
        if [ -n "$PUBLIC_IP" ]; then
            log_info "헬스 체크 수행 중..."
            if curl -s -o /dev/null -w "%{http_code}" "http://$PUBLIC_IP/health" | grep -q "200"; then
                log_info "서버가 정상적으로 실행 중입니다."
            else
                log_warn "서버가 아직 준비되지 않았습니다."
            fi
        fi
    else
        log_warn "배포된 리소스가 없습니다."
    fi

    cd ..
}

# ========================
# SSH 접속
# ========================
connect_ssh() {
    cd "$TERRAFORM_DIR"
    PUBLIC_IP=$(terraform output -raw public_ip 2>/dev/null || echo "")
    cd ..

    if [ -z "$PUBLIC_IP" ]; then
        log_error "인스턴스를 찾을 수 없습니다. 먼저 'apply' 명령을 실행하세요."
        exit 1
    fi

    log_info "SSH 접속: ubuntu@$PUBLIC_IP"
    ssh -i "${SSH_KEY_PATH}" ubuntu@"$PUBLIC_IP"
}

# ========================
# 메인 함수
# ========================
main() {
    case "${1:-}" in
        init)
            check_terraform
            setup_ssh_key
            terraform_init
            ;;
        plan)
            check_terraform
            terraform_init
            terraform_plan
            ;;
        apply)
            check_terraform
            setup_ssh_key
            terraform_init
            terraform_apply
            ;;
        deploy)
            check_terraform
            deploy_project
            ;;
        setup)
            check_terraform
            setup_ssh_key
            terraform_init
            terraform_apply
            deploy_project
            check_status
            ;;
        destroy)
            check_terraform
            terraform_destroy
            ;;
        status)
            check_terraform
            check_status
            ;;
        ssh)
            connect_ssh
            ;;
        output)
            cd "$TERRAFORM_DIR"
            terraform output
            cd ..
            ;;
        *)
            echo "사용법: $0 {init|plan|apply|deploy|setup|destroy|status|ssh|output}"
            echo ""
            echo "명령어:"
            echo "  init    - Terraform 초기화"
            echo "  plan    - 실행 계획 확인"
            echo "  apply   - 인프라 생성"
            echo "  deploy  - 프로젝트 코드 배포"
            echo "  setup   - 전체 설정 (init + apply + deploy)"
            echo "  destroy - 모든 리소스 삭제"
            echo "  status  - 현재 상태 확인"
            echo "  ssh     - EC2 인스턴스에 SSH 접속"
            echo "  output  - Terraform 출력 값 표시"
            echo ""
            echo "워크플로우:"
            echo "  1. 처음 시작: ./terraform/deploy.sh setup"
            echo "  2. 코드 변경 후 재배포: ./terraform/deploy.sh deploy"
            echo "  3. 인프라 변경: ./terraform/deploy.sh plan && ./terraform/deploy.sh apply"
            echo "  4. 종료: ./terraform/deploy.sh destroy"
            exit 1
            ;;
    esac
}

# 스크립트 실행
main "$@"
