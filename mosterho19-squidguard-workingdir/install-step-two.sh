#!/bin/bash
set -e

echo "This program will perform the second step to install mosterho19/squidguard."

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

        read -p "Enter your WPAD hostname or IP [default: wpad.${DOMAIN_NAME}]: " input_wpad
        WPAD_HOST="${input_wpad:-wpad.${DOMAIN_NAME}}"

        read -p "Enter your Squid Proxy hostname or IP [default: proxy.${DOMAIN_NAME}]: " input_proxy
        PROXY_HOST="${input_proxy:-proxy.${DOMAIN_NAME}}"

        DEFAULT_IP="$(hostname -I | awk '{print $1}')"
        read -p "Enter your Proxy Server LAN IP for the SSL certificate SAN [default: ${DEFAULT_IP}]: " input_ip
        SERVER_IP="${input_ip:-$DEFAULT_IP}"

        echo ""
        echo 'The FTP site used to download the blacklists allows the user to be "anonymous", so please follow netiquette and use a legitimate email address as the password.'
        read -p "Enter your email address for downloading the latest SquidGuard blacklist [default: admin@${DOMAIN_NAME}]: " input_email
        EMAIL_ADDRESS="${input_email:-admin@${DOMAIN_NAME}}"

        echo ""
        echo "--- SSL Bump Certificate Settings ---"
        read -p "Enter Country Code (2 letters) [default: US]: " input_c
        SUBJ_C="${input_c:-US}"

        read -p "Enter State/Province [default: Your State/Province]: " input_st
        SUBJ_ST="${input_st:-Your State/Province}"

        read -p "Enter Organization Name [default: Your Organization Name]: " input_o
        SUBJ_O="${input_o:-Your Organization Name}"

        read -p "Enter Client Certificate Name [default: client-01]: " input_client
        CLIENT_NAME="${input_client:-client-01}"

        read -s -p "Enter Client .p12 Export Password [default: ChangeMe123!]: " input_p12_pass
        echo ""
        CLIENT_P12_PASS="${input_p12_pass:-ChangeMe123!}"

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
VERSION=3.0
DOMAIN_NAME=${DOMAIN_NAME}
WPAD_HOST=${WPAD_HOST}
WPAD_PORT=80
PROXY_HOST=${PROXY_HOST}
PROXY_PORT=3128
EMAIL_ADDRESS=${EMAIL_ADDRESS}
EOF

        # Update ServerAdmin email in c-icap.conf if the file exists
        if [ -f "./c-icap/c-icap.conf" ]; then
            echo "Updating ServerAdmin email in ./c-icap/c-icap.conf..."
            sed -i "s|^ServerAdmin .*|ServerAdmin ${EMAIL_ADDRESS}|" ./c-icap/c-icap.conf
        fi

        # Export variables and invoke generate-certificates.sh as a separate script
        export DOMAIN_NAME SERVER_IP SUBJ_C SUBJ_ST SUBJ_O CLIENT_NAME CLIENT_P12_PASS
        echo "Running generate-certificates.sh..."
        bash "$PROJECT_DIR/generate-certificates.sh"
        
        # Ensure whitelists directory and domains file exist and are writable by www-data (UID 33)
        #mkdir -p "$WORK_DIR/squidguard/db/whitelists"
        #touch "$WORK_DIR/squidguard/db/whitelists/domains"
        sudo chown -R proxy:proxy "$WORK_DIR/squidguard/db/whitelists"
        sudo chmod 775 "$WORK_DIR/squidguard/db/whitelists"
        sudo chmod 664 "$WORK_DIR/squidguard/db/whitelists/domains"

        # Safely load .env variables into the current shell
        set -a
        source .env
        set +a

        echo "Docker pull..."
        sudo docker compose pull --ignore-buildable

        echo "Docker build & create..."
        sudo docker compose build c-icap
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
