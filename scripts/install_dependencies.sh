#!/bin/bash
set -e

if ! command -v docker &> /dev/null; then
  echo "Installing Docker..."
  sudo yum install -y docker || sudo apt-get install -y docker.io
  sudo service docker start
  sudo usermod -aG docker ec2-user || true
fi
