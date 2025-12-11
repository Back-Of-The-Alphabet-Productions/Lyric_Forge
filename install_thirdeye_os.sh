#!/bin/bash
set -e

echo "🔱 ThirdEye_O.S — FULL AUTO INSTALLER INITIALIZING..."

#==============================#
#   SYSTEM PREP
#==============================#

sudo apt update && sudo apt upgrade -y
sudo apt install -y git curl ufw build-essential

#==============================#
#   NODE.JS
#==============================#

echo "📦 Installing Node.js 20.x..."
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt install -y nodejs

#==============================#
#   POSTGRESQL
#==============================#

echo "🐘 Installing PostgreSQL..."
sudo apt install -y postgresql postgresql-contrib
sudo systemctl enable postgresql
sudo systemctl start postgresql

sudo -u postgres psql <<EOF
CREATE USER thirdeye WITH PASSWORD 'thirdeye_pass';
CREATE DATABASE thirdeye_os OWNER thirdeye;
EOF

#==============================#
#   PROJECT SETUP
#==============================#

echo "📁 Creating project directories at /var/www/thirdeye-os..."
sudo mkdir -p /var/www/thirdeye-os
sudo chown $USER:$USER /var/www/thirdeye-os
cd /var/www/thirdeye-os

# BACKEND
echo "🔧 Installing backend..."
git clone https://github.com/<yourname>/thirdeye-backend.git backend || mkdir backend
cd backend
npm install
cp .env.example .env || echo "⚠️ Remember to create your .env file!"
cd ..

# FRONTEND
echo "🎨 Installing frontend..."
git clone https://github.com/<yourname>/thirdeye-frontend.git frontend || mkdir frontend
cd frontend
npm install
npm run build
cd ..

#==============================#
#   PROCESS MANAGER
#==============================#

echo "🚦 Setting up PM2..."
sudo npm install -g pm2
pm2 start backend/src/index.js --name thirdeye-backend
pm2 save
pm2 startup systemd -u $USER --hp $HOME

#==============================#
#   NGINX REVERSE PROXY
#==============================#

echo "🌐 Installing Nginx & configuring reverse proxy..."
sudo apt install -y nginx
sudo rm -f /etc/nginx/sites-enabled/default

sudo tee /etc/nginx/sites-available/thirdeye.conf > /dev/null <<EOF
server {
    listen 80;
    server_name _;

    location /api/ {
        proxy_pass http://127.0.0.1:4000/;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
    }

    location / {
        root /var/www/thirdeye-os/frontend/out;
        try_files \$uri /index.html;
    }
}
EOF

sudo ln -s /etc/nginx/sites-available/thirdeye.conf /etc/nginx/sites-enabled/thirdeye.conf
sudo nginx -t
sudo systemctl reload nginx

#==============================#
#   FIREWALL
#==============================#

echo "🛡️ Configuring UFW firewall..."
sudo ufw allow 'Nginx Full'
sudo ufw allow OpenSSH
sudo ufw --force enable

#==============================#
#   COMPLETION
#==============================#

echo "🎉 ThirdEye_O.S INSTALLATION COMPLETE!"
echo "Visit your server's IP in the browser to access the app."
echo "Backend → running under PM2"
echo "Frontend → served via Nginx"
echo "Database → thirdeye_os"
