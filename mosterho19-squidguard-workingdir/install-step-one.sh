#!/bin/bash
set -e

echo "This program will perform the first step to install mosterho19/squidguard."

# Dynamically resolve the directory where this script lives
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR" || exit 1

while true; do
    read -p "Are you ready? (y/n): " y_n

    case "$y_n" in
    [Yy]*)
        echo ""
        echo "--- Network & Proxy Settings ---"
        read -p "Enter your local domain name [default: yourdomain.local]: " input_domain
        DOMAIN_NAME="${input_domain:-yourdomain.local}"

        read -p "Enter your Squid Proxy hostname or IP [default: proxy.${DOMAIN_NAME}]: " input_proxy
        PROXY_HOST="${input_proxy:-proxy.${DOMAIN_NAME}}"

        DEFAULT_IP="$(hostname -I | awk '{print $1}')"
        read -p "Enter your Proxy Server LAN IP for the SSL certificate SAN [default: ${DEFAULT_IP}]: " input_ip
        SERVER_IP="${input_ip:-$DEFAULT_IP}"

        echo ""
        echo 'The FTP site used to download the blacklists allows the user to be "anonymous", so please follow netiquette and use a legitimate email address as the password.'
        read -p "Enter your email address for downloading the latest SquidGuard blacklist [default: admin@${DOMAIN_NAME}]: " input_email
        EMAIL_ADDRESS="${input_email:-admin@${DOMAIN_NAME}}"

        # Update /etc/hosts with FQDN and short hostname
        SHORT_HOST="$(hostname -s)"
        FQDN="${SHORT_HOST}.${DOMAIN_NAME}"
        echo "Updating /etc/hosts for ${FQDN}..."
        if grep -qE "^127\.0\.1\.1\s+" /etc/hosts; then
            sudo sed -i "s/^127\.0\.1\.1\s.*/127.0.1.1\t${FQDN} ${SHORT_HOST}/" /etc/hosts
        else
            echo -e "127.0.1.1\t${FQDN} ${SHORT_HOST}" | sudo tee -a /etc/hosts >/dev/null
        fi

        echo "Creating .env file in $PROJECT_DIR..."
        cat <<EOF >.env
# Domain and host configuration for WPAD and Squid Proxy
VERSION=1.1
DOMAIN_NAME=${DOMAIN_NAME}
PROXY_HOST=${PROXY_HOST}
PROXY_PORT=3128
EMAIL_ADDRESS=${EMAIL_ADDRESS}
EOF

        # Safely load .env variables into the current shell
        set -a
        source .env
        set +a

        echo "Docker pull..."
        sudo docker compose pull --ignore-buildable

        echo "Docker build & create..."
        sudo docker compose create

        sudo docker compose ps -a
        echo "Setup complete! Review .env if you need to adjust domains or ports, then run install-step-two.sh."
        break
        ;;
    [Nn]*)
        echo "Exiting script."
        exit 0
        ;;
    *)
        echo "Please answer yes or no."
        ;;
    esac
done
