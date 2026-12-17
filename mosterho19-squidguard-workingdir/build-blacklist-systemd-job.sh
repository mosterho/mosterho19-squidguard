#!/bin/bash
######################################################################################################
## This script will create a systemd service and timer for updating the SquidGuard blacklist.
######################################################################################################

## Prompt for schedule with defaults
read -rp "Enter days of the week (e.g., Mon..Fri, Wed,Sat, or daily) [Wed,Sat]: " TIMER_DAYS
TIMER_DAYS=${TIMER_DAYS:-Wed,Sat}

read -rp "Enter time of day in 24-hour format (HH:MM:SS) [02:00:00]: " TIMER_TIME
TIMER_TIME=${TIMER_TIME:-02:00:00}

if [[ "${TIMER_DAYS,,}" == "daily" || "${TIMER_DAYS,,}" == "everyday" ]]; then
    ON_CALENDAR="*-*-* ${TIMER_TIME}"
else
    ON_CALENDAR="${TIMER_DAYS} *-*-* ${TIMER_TIME}"
fi

## Validate syntax before modifying system files
if ! systemd-analyze calendar "$ON_CALENDAR" >/dev/null 2>&1; then
    echo "Error: '$ON_CALENDAR' is not a valid systemd OnCalendar format. Exiting."
    exit 1
fi

echo "Schedule validated: $ON_CALENDAR"

## Step 1: Create service file
sudo tee /etc/systemd/system/squidguard-update.service >/dev/null <<'EOF'
[Unit]
Description=Update SquidGuard Blacklist

[Service]
Type=oneshot
ExecStart=/opt/mosterho19-squidguard-workingdir/update-blacklist.sh
EOF

## Step 2: Create timer file
sudo tee /etc/systemd/system/squidguard-update.timer >/dev/null <<EOF
[Unit]
Description=Run SquidGuard Blacklist Update (${ON_CALENDAR})

[Timer]
OnCalendar=${ON_CALENDAR}
Persistent=true

[Install]
WantedBy=timers.target
EOF

## Step 3: Set permissions, reload systemd, and enable timer
sudo chmod 755 /opt/mosterho19-squidguard-workingdir/*.sh
sudo systemctl daemon-reload
sudo systemctl enable --now squidguard-update.timer

echo "Service and timer successfully installed and enabled."

## Step 4: Optional immediate run
read -rp "Would you like to run the blacklist update now? (takes ~2 mins) [y/N]: " RUN_NOW
if [[ "$RUN_NOW" =~ ^[Yy]$ ]]; then
    echo "Running squidguard-update.service... Please wait, this may appear frozen for ~2 minutes."
    sudo systemctl start squidguard-update.service
    echo "Update complete! Recent logs:"
    sudo journalctl -u squidguard-update.service -n 10 --no-pager
fi
