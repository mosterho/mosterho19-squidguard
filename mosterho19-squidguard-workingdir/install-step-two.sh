#!/bin/bash

echo "This program will perform the second step to install mosterho19/squidguard."

# Dynamically resolve the directory where this script lives
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "Project directory is: $PROJECT_DIR"
cd "$PROJECT_DIR" || {
    echo "Error: Could not change to $PROJECT_DIR"; exit 1
}

# Safely load .env if present
if [ -f "$PROJECT_DIR/.env" ]; then
    set -a
    # shellcheck disable=SC1091
    source "$PROJECT_DIR/.env"
    set +a
fi

while true; do
    read -p "Are you ready? (y/n): " y_n

    case "$y_n" in
    [Yy]*)
        echo "Starting step two..."
        echo "You will see this process pause a couple times, especially while building the blacklists."

        sudo docker compose up -d

        # 1. Install the unified update-squidguard.sh script to /usr/local/bin
        sudo install -o root -g root -m 750 "$PROJECT_DIR/update-squidguard.sh" /usr/local/bin/update-squidguard.sh

        # 2. Prepare shared directories and files with UID 33 (www-data) write access
        #mkdir -p "$PROJECT_DIR/squidguard/db/whitelists"
        #touch "$PROJECT_DIR/squidguard/db/whitelists/domains" "$PROJECT_DIR/squidguard/web-update.log"
        touch "$PROJECT_DIR/squidguard/web-update.log"

        sudo chown 33:33 "$PROJECT_DIR/squidGuard.conf.template" "$PROJECT_DIR/squidguard/web-update.log"
        sudo chmod 664 "$PROJECT_DIR/squidGuard.conf.template" "$PROJECT_DIR/squidguard/web-update.log"

        sudo chown -R 13:33 "$PROJECT_DIR/squidguard/db/whitelists"
        sudo chmod 775 "$PROJECT_DIR/squidguard/db/whitelists"
        sudo chmod 666 "$PROJECT_DIR/squidguard/db/whitelists/domains"

        # 3. Download UT1 blacklists, extract, compile active DBs, and reload Squid
        if ! sudo /usr/local/bin/update-squidguard.sh --download; then
            echo "The download of the blacklists failed. Attempting last resort download from Azure Blob storage..."
            if ! sudo bash "$PROJECT_DIR/last-resort-download.sh"; then
                echo "The last resort download also failed. Please check your internet connection and try again."
                exit 1
            fi

            # Extract the last-resort archive, compile active DBs, and reload Squid
            sudo /usr/local/bin/update-squidguard.sh --extract
        fi

        # 4. Create the systemd path unit to watch squidGuard.conf.template
        sudo tee /etc/systemd/system/squidguard-reload.path >/dev/null <<EOF
[Unit]
Description=Watch squidGuard.conf.template for changes

[Path]
PathModified=$PROJECT_DIR/squidGuard.conf.template

[Install]
WantedBy=multi-user.target
EOF

        # 5. Create the systemd oneshot service unit triggered by the path watcher
        sudo tee /etc/systemd/system/squidguard-reload.service >/dev/null <<'EOF'
[Unit]
Description=Compile SquidGuard DBs and reload Squid

[Service]
Type=oneshot
ExecStart=/usr/local/bin/update-squidguard.sh
EOF

        # 6. Reload systemd and enable the path watcher
        sudo systemctl daemon-reload
        sudo systemctl enable --now squidguard-reload.path

        # 7. Install and enable the scheduled blacklist download timer (defaults: Wed,Sat 02:00:00)
        sudo bash "$PROJECT_DIR/build-blacklist-systemd-job.sh" --default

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
