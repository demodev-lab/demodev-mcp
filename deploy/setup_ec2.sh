#!/bin/bash

# EC2 Ubuntu 22.04 서버 초기 설정 스크립트
# 실행: bash setup_ec2.sh

set -e  # 에러 발생 시 스크립트 중단

echo "==================================================="
echo "MCP Outsourcing Server EC2 설정 시작"
echo "==================================================="

# 시스템 업데이트
echo "1. 시스템 패키지 업데이트..."
sudo apt update && sudo apt upgrade -y

# 필수 패키지 설치
echo "2. 필수 패키지 설치..."
sudo apt install -y \
    curl \
    git \
    nginx \
    build-essential \
    libssl-dev \
    zlib1g-dev \
    libbz2-dev \
    libreadline-dev \
    libsqlite3-dev \
    wget \
    llvm \
    libncurses5-dev \
    libncursesw5-dev \
    xz-utils \
    tk-dev \
    libffi-dev \
    liblzma-dev \
    python3-openssl

# UV 설치
echo "3. UV 패키지 매니저 설치..."
curl -LsSf https://astral.sh/uv/install.sh | sh
source $HOME/.local/bin/env

# UV PATH 영구 설정
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
source ~/.bashrc

# 프로젝트 디렉토리 설정
echo "4. 프로젝트 클론 및 설정..."
cd /home/ubuntu

# 기존 디렉토리가 있으면 백업
if [ -d "demodev-mcp" ]; then
    echo "기존 프로젝트 디렉토리 백업..."
    sudo mv demodev-mcp demodev-mcp.backup.$(date +%Y%m%d_%H%M%S)
fi

# Git 리포지토리 클론 (실제 리포지토리 URL로 변경 필요)
# git clone https://github.com/yourusername/demodev-mcp.git
# 또는 파일 직접 복사
echo "프로젝트 파일을 /home/ubuntu/demodev-mcp에 복사해주세요."

cd demodev-mcp

# Python 3.11 설치 및 가상환경 설정
echo "5. Python 환경 설정..."
uv python install 3.11
uv sync

# 환경 변수 파일 설정
echo "6. 환경 변수 설정..."
if [ ! -f .env ]; then
    cp .env.example .env
    echo "⚠️  .env 파일을 편집하여 실제 값을 입력해주세요:"
    echo "   - NOTION_TOKEN"
    echo "   - NOTION_DATABASE_ID"
fi

# SSL 인증서 디렉토리 생성
echo "7. SSL 인증서 디렉토리 생성..."
sudo mkdir -p /etc/nginx/ssl
echo "⚠️  Cloudflare Origin Certificate를 다음 위치에 복사해주세요:"
echo "   - /etc/nginx/ssl/cloudflare.crt"
echo "   - /etc/nginx/ssl/cloudflare.key"

# Systemd 서비스 파일 설치
echo "8. Systemd 서비스 설정..."
sudo cp deploy/mcp-server.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable mcp-server

# Nginx 설정
echo "9. Nginx 설정..."
sudo cp deploy/nginx.conf /etc/nginx/sites-available/mcp
sudo ln -sf /etc/nginx/sites-available/mcp /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default

# Nginx 설정 테스트
echo "10. Nginx 설정 검증..."
sudo nginx -t

# 서비스 시작
echo "11. 서비스 시작..."
sudo systemctl start mcp-server
sudo systemctl restart nginx

# 상태 확인
echo "12. 서비스 상태 확인..."
sudo systemctl status mcp-server --no-pager
sudo systemctl status nginx --no-pager

# 방화벽 설정 (UFW)
echo "13. 방화벽 설정..."
sudo ufw allow 22/tcp   # SSH
sudo ufw allow 443/tcp  # HTTPS
sudo ufw allow 80/tcp   # HTTP (리다이렉트용)
sudo ufw --force enable

echo "==================================================="
echo "설정 완료!"
echo "==================================================="
echo ""
echo "다음 단계:"
echo "1. .env 파일 편집: nano /home/ubuntu/demodev-mcp/.env"
echo "2. SSL 인증서 복사:"
echo "   sudo nano /etc/nginx/ssl/cloudflare.crt"
echo "   sudo nano /etc/nginx/ssl/cloudflare.key"
echo "3. 서비스 재시작:"
echo "   sudo systemctl restart mcp-server"
echo "   sudo systemctl restart nginx"
echo "4. 로그 확인:"
echo "   sudo journalctl -u mcp-server -f"
echo "5. Cloudflare DNS 설정:"
echo "   A 레코드: mcp.demodev.io → $(curl -s ifconfig.me)"
echo ""
echo "테스트:"
echo "   curl https://mcp.demodev.io/health"