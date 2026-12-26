#!/bin/bash
######################################################################################################
## Creates or updates the systemd service and timer for downloading & updating SquidGuard blacklists.
## Usage:
##   ./build-blacklist-systemd-job.sh            -> Interactive prompts for schedule & immediate run
##   ./build-blacklist-systemd-job.sh --default  -> Non-interactive install (daily 02:00:00, no immediate run)
######################################################################################################

set -euo pipefail

MODE="${1:-interactive}"

if [[ "$MODE" == "--default" ]]; then
    TIMER_DAYS="daily"
    TIMER_TIME="02:00:00"
    RUN_NOW="n"
else
    ## Prompt for schedule with defaults
    read -rp "Enter days of the week (e.g., Mon..Fri, Wed,Sat, or daily) [daily]: " TIMER_DAYS
    TIMER_DAYS=${TIMER_DAYS:-daily}

    read -rp "Enter time of day in 24-hour format (HH:MM:SS) [02:00:00]: " TIMER_TIME
    TIMER_TIME=${TIMER_TIME:-02:00:00}
fi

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

## Create the systemd service for automatic UT1 blacklist downloads
sudo tee /etc/systemd/system/squidguard-nightly-update.service >/dev/null <<'EOF'
[Unit]
Description=Scheduled UT1 Blacklist Download and SquidGuard Rebuild
Wants=network-online.target
After=network-online.target docker.service

[Service]
Type=oneshot
ExecStart=/usr/local/bin/update-squidguard.sh --download
EOF

## Create the systemd timer using the validated $ON_CALENDAR schedule
sudo tee /etc/systemd/system/squidguard-nightly-update.timer >/dev/null <<EOF
[Unit]
Description=Run SquidGuard UT1 Blacklist Update ($ON_CALENDAR)

[Timer]
OnCalendar=$ON_CALENDAR
RandomizedDelaySec=600
Persistent=true

[Install]
WantedBy=timers.target
EOF

## Reload systemd and enable timer
sudo systemctl daemon-reload
sudo systemctl enable --now squidguard-nightly-update.timer

echo "Service and timer (squidguard-nightly-update) successfully installed and enabled."

## Optional immediate run (interactive mode only)
if [[ "$MODE" != "--default" ]]; then
    read -rp "Would you like to run the blacklist update now? (takes ~2 mins) [y/N]: " RUN_NOW
    if [[ "$RUN_NOW" =~ ^[Yy]$ ]]; then
        echo "Running squidguard-nightly-update.service... Please wait, this may appear frozen for ~2 minutes."
        sudo systemctl start squidguard-nightly-update.service
        echo "Update complete! Recent logs:"
        sudo journalctl -u squidguard-nightly-update.service -n 10 --no-pager
    fi
fi
