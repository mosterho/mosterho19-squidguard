#!/bin/bash
set -e

echo "============================================================"
echo " WARNING: This will completely remove the Squid/SquidGuard/"
echo "          c-icap/ClamAV Docker stack and local directories."
echo "============================================================"
read -p "Are you sure you want to uninstall everything? (y/n): " confirm

case "$confirm" in
[Yy]*)
    PROJECT_DIR="/opt/mosterho19-squidguard-workingdir"
    REAL_USER="${SUDO_USER:-$USER}"
    ##USER_HOME=$(eval echo "~$REAL_USER")
    if [ -n "$SUDO_USER" ]; then
        REAL_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)
    else
        REAL_HOME="$HOME"
    fi
    echo "real user is $REAL_USER"
    echo "real home is $REAL_HOME"

    # 1. Copy certificates and whitelist in case you want to keep them
    if [ -d "$PROJECT_DIR/certs" ]; then
        echo "Copying certificates to $REAL_HOME/mosterho19-squidguard-certs-backup..."
        mkdir -p "$REAL_HOME/mosterho19-squidguard-certs-backup"
        sudo cp -r "$PROJECT_DIR/certs" "$REAL_HOME/mosterho19-squidguard-certs-backup/"
    fi
    if [ -d "$PROJECT_DIR/squidguard/db/whitelists" ]; then
        echo "Copying whitelist to $REAL_HOME/mosterho19-squidguard-whitelist-backup..."
        mkdir -p "$REAL_HOME/mosterho19-squidguard-whitelist-backup"
        sudo cp -r "$PROJECT_DIR/squidguard/db/whitelists/domains" "$REAL_HOME/mosterho19-squidguard-whitelist-backup/"
    fi

    # 2. Stop and remove Docker containers, networks, and named volumes
    if [ -f "$PROJECT_DIR/docker-compose.yml" ]; then
        echo "Stopping and removing Docker containers and volumes..."
        cd "$PROJECT_DIR"
        sudo docker compose down -v --remove-orphans || true
    fi

    # 3. Remove custom c-icap local image if present
    echo "Removing local c-icap Docker image (if present)..."
    #sudo docker rmi local/c-icap:latest mosterho19-squidguard-workingdir-c-icap:latest 2>/dev/null || true
    sudo docker rmi clamav/clamav mosterho19/c-icap mosterho19/squidguard php:8-apache 2>/dev/null || true

    # 4. Disable and remove systemd blacklist update timer/service if installed

    # Disable and remove systemd blacklist update timer/service if installed
    if systemctl list-unit-files | grep -q "squidguard-reload"; then
        echo "Disabling and removing squidguard-reload systemd path/service..."
        sudo systemctl disable --now squidguard-reload.service squidguard-reload.path 2>/dev/null || true
        sudo rm -f /etc/systemd/system/squidguard-reload.service /etc/systemd/system/squidguard-reload.path
        sudo systemctl daemon-reload
        sudo systemctl reset-failed
    fi

    if systemctl list-unit-files | grep -q "squidguard-nightly-update"; then
        echo "Disabling and removing squidguard-nightly-update systemd timer/service..."
        sudo systemctl disable --now squidguard-nightly-update.service squidguard-nightly-update.timer 2>/dev/null || true
        sudo rm -f /etc/systemd/system/squidguard-nightly-update.service /etc/systemd/system/squidguard-nightly-update.timer
        sudo systemctl daemon-reload
        sudo systemctl reset-failed
    fi

    # 5. Remove /opt working directory and cloned repo in user's home folder
    echo "Removing $PROJECT_DIR..."
    sudo rm -rf "$PROJECT_DIR"

    if [ -d "$REAL_HOME/mosterho19-squidguard" ]; then
        echo "Removing $REAL_HOME/mosterho19-squidguard..."
        sudo rm -rf "$REAL_HOME/mosterho19-squidguard"
    fi

    # Remove the global update script if installed
    if [ -f /usr/local/bin/update-squidguard.sh ]; then
        echo "Removing /usr/local/bin/update-squidguard.sh..."
        sudo rm -f /usr/local/bin/update-squidguard.sh
    fi

    echo ""
    echo "Server cleanup complete!"
    echo "REMINDER: On each Windows/client PC where you installed the proxy certificate,"
    echo "open 'Manage computer certificates' -> 'Trusted Root Certification Authorities',"
    echo "locate your internal Root CA by its Organization (Issued To) name, and delete it."
    echo "(Be careful NOT to delete any built-in Windows/system root certificates!)"
    ;;
*)
    echo "Uninstall cancelled."
    exit 0
    ;;
esac
