#!/usr/bin/env bash
set -euo pipefail

# 1. Add 2 GB swap so tsc / vite build do not OOM on t3.micro (1 GiB RAM)
if [ ! -f /swapfile ]; then
  sudo fallocate -l 2G /swapfile
  sudo chmod 600 /swapfile
  sudo mkswap /swapfile
  sudo swapon /swapfile
  echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
fi

# 2. Update packages & install Node.js 20 LTS, Nginx, git, curl
sudo apt-get update -y
sudo apt-get install -y curl git nginx ca-certificates

if ! command -v node >/dev/null 2>&1 || [ "$(node -v | cut -d. -f1 | tr -d 'v')" -lt 22 ]; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo apt-get install -y nodejs
fi

# 3. Install PM2 globally
sudo npm install -g pm2

# 4. Prepare app directory and download AWS RDS global CA bundle
sudo mkdir -p /var/www/freelanceflow
sudo chown -R "$USER":"$USER" /var/www/freelanceflow
curl -fsSL https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem -o /var/www/freelanceflow/rds-global-bundle.pem

# 5. Enable Nginx
sudo systemctl enable nginx
sudo systemctl start nginx

echo "EC2 base setup complete: Node $(node -v), npm $(npm -v), PM2 $(pm2 -v)"
