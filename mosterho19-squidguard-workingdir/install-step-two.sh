#!/bin/bash

echo "This program will perform the second step to install mosterho19/squidguard."

# Dynamically resolve the directory where this script lives
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE}")" && pwd)"
echo "Project directory is: $PROJECT_DIR"
cd "$PROJECT_DIR" || {
    echo "Error: Could not change to $PROJECT_DIR"; exit 1
}

# Safely load .env if present
if [ -f "$PROJECT_DIR/.env" ]; then
    set -a
    source "$PROJECT_DIR/.env"
    set +a
fi

while true; do
    read -p "Are you ready? (y/n): " y_n

    case "$y_n" in
    [Yy]*)
        echo "Starting step two..."
        echo "You will see squidguard start, stop, and restart a couple times while building the blacklists."

        sudo docker compose up -d

        sudo bash "$PROJECT_DIR/update-blacklist.sh"
        DOWNLOADRESULT=$?

        if [ $DOWNLOADRESULT -ne 0 ]; then
            echo "The download of the blacklists failed. Attempting last resort download from Azure Blob storage..."
            sudo bash "$PROJECT_DIR/last-resort-download.sh"
            DOWNLOADRESULT2=$?

            if [ $DOWNLOADRESULT2 -ne 0 ]; then
                echo "The last resort download also failed. Please check your internet connection and try again."
                exit 1
            fi

            # Rebuild the blacklists and whitelist using the last-resort archive
            sudo bash "$PROJECT_DIR/update-blacklist-part2.sh" "$DOWNLOADRESULT2"
        fi

        # Copy the update-squidguard.sh script to /usr/local/bin with root ownership and 750 permissions
        sudo install -o root -g root -m 750 "$PROJECT_DIR/update-squidguard.sh" /usr/local/bin/update-squidguard.sh

        # Set up permissions for SquidGuard Web Manager (UID 33 = www-data)
        sudo touch "$PROJECT_DIR/squidguard/web-update.log"
        sudo chown 13:33 "$PROJECT_DIR/squidGuard.conf.template" "$PROJECT_DIR/squidguard/web-update.log"
        sudo chmod 664 "$PROJECT_DIR/squidGuard.conf.template" "$PROJECT_DIR/squidguard/web-update.log"
        if [ -f /usr/local/bin/update-squidguard.sh ]; then
            sudo chown root:root /usr/local/bin/update-squidguard.sh
            sudo chmod 750 /usr/local/bin/update-squidguard.sh
        fi

        # Ensure whitelists directory and domains file exist and are writable by www-data (UID 33)
        #mkdir -p "$PROJECT_DIR/squidguard/db/whitelists"
        #touch "$PROJECT_DIR/squidguard/db/whitelists/domains"
        sudo chown -R 13:33 "$PROJECT_DIR/squidguard/db/whitelists"
        sudo chmod 775 "$PROJECT_DIR/squidguard/db/whitelists"
        sudo chmod 666 "$PROJECT_DIR/squidguard/db/whitelists/domains"

        # Create the systemd path unit to watch squidGuard.conf.template
        sudo tee /etc/systemd/system/squidguard-reload.path >/dev/null <<EOF
[Unit]
Description=Watch squidGuard.conf.template for changes

[Path]
PathModified=/opt/mosterho19-squidguard-workingdir/squidGuard.conf.template

[Install]
WantedBy=multi-user.target
EOF

        # Create the systemd oneshot service unit triggered by the path watcher
        sudo tee /etc/systemd/system/squidguard-reload.service >/dev/null <<'EOF'
[Unit]
Description=Compile SquidGuard DBs and reload Squid

[Service]
Type=oneshot
ExecStart=/usr/local/bin/update-squidguard.sh
EOF

        # 7. Create the nightly systemd service for automatic UT1 blacklist downloads
        sudo tee /etc/systemd/system/squidguard-nightly-update.service >/dev/null <<'EOF'
[Unit]
Description=Nightly UT1 Blacklist Download and SquidGuard Rebuild
Wants=network-online.target
After=network-online.target docker.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/update-squidguard.sh --download
EOF

        # 8. Create the nightly systemd timer (runs daily at 2:00 AM with a random 10-min jitter)
        sudo tee /etc/systemd/system/squidguard-nightly-update.timer >/dev/null <<'EOF'
[Unit]
Description=Run SquidGuard UT1 Blacklist Update Nightly at 2:00 AM

[Timer]
OnCalendar=*-*-* 02:00:00
RandomizedDelaySec=600
Persistent=true

[Install]
WantedBy=timers.target
EOF

        # 9. Reload systemd and enable both the path watcher and nightly timer
        sudo systemctl daemon-reload
        sudo systemctl enable --now squidguard-reload.path
        sudo systemctl enable --now squidguard-nightly-update.timer

        echo "Step two complete! SquidGuard and WPAD are up and running."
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
