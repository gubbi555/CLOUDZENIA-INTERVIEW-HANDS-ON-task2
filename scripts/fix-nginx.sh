#!/bin/bash
# Fix NGINX Docker Proxy Configuration

echo "Fixing NGINX configuration for Docker proxy..."

# Remove conflicting config
sudo rm -f /etc/nginx/conf.d/docker.conf

# Create proper configuration
sudo tee /etc/nginx/conf.d/custom.conf << 'EOF'
server {
    listen 80 default_server;
    server_name _;
    
    location /docker {
        rewrite ^/docker(.*) /$1 break;
        proxy_pass http://localhost:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
    
    location / {
        root /usr/share/nginx/html;
        index index.html;
    }
}
EOF

# Disable default server block
sudo mv /etc/nginx/nginx.conf /etc/nginx/nginx.conf.bak
sudo tee /etc/nginx/nginx.conf << 'EOF'
user nginx;
worker_processes auto;
error_log /var/log/nginx/error.log;
pid /run/nginx.pid;

events {
    worker_connections 1024;
}

http {
    log_format  main  '$remote_addr - $remote_user [$time_local] "$request" '
                      '"$status $body_bytes_sent "$http_referer" '
                      '"$http_user_agent" "$http_x_forwarded_for"';

    access_log  /var/log/nginx/access.log  main;
    sendfile            on;
    tcp_nopush          on;
    tcp_nodelay         on;
    keepalive_timeout   65;
    types_hash_max_size 4096;
    include             /etc/nginx/mime.types;
    default_type        application/octet-stream;
    
    include /etc/nginx/conf.d/*.conf;
}
EOF

# Test and reload
sudo nginx -t
sudo systemctl reload nginx

echo "Testing..."
echo "NGINX root:"
curl -s http://localhost/
echo ""
echo "Docker proxy:"
curl -s http://localhost/docker
echo ""
echo "Done!"