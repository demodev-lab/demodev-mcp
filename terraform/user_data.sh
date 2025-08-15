#!/bin/bash

# EC2 인스턴스 초기화 스크립트 (User Data)
# 인스턴스 생성 시 자동으로 실행됩니다.

set -e

# 로그 파일 설정
LOG_FILE="/var/log/user-data.log"
exec > >(tee -a "$LOG_FILE")
exec 2>&1

echo "=========================================="
echo "EC2 User Data 스크립트 시작: $(date)"
echo "=========================================="

# 시스템 업데이트
echo "시스템 패키지 업데이트 중..."
apt-get update
apt-get upgrade -y

# 기본 패키지 설치
echo "필수 패키지 설치 중..."
apt-get install -y \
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
    python3-openssl \
    python3-pip \
    unzip

# UV 패키지 매니저 설치
echo "UV 패키지 매니저 설치 중..."
curl -LsSf https://astral.sh/uv/install.sh | sh

# UV PATH 설정 (ubuntu 사용자용)
echo 'export PATH="/home/ubuntu/.local/bin:$PATH"' >> /home/ubuntu/.bashrc

# 프로젝트 디렉토리 생성
mkdir -p /home/ubuntu/demodev-mcp
chown -R ubuntu:ubuntu /home/ubuntu/demodev-mcp

# Nginx 기본 설정 제거
rm -f /etc/nginx/sites-enabled/default

# Nginx SSL 디렉토리 생성
mkdir -p /etc/nginx/ssl

# CloudWatch Agent 설치 (선택사항)
# wget https://s3.amazonaws.com/amazoncloudwatch-agent/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb
# dpkg -i -E ./amazon-cloudwatch-agent.deb

echo "=========================================="
echo "EC2 User Data 스크립트 완료: $(date)"
echo "=========================================="