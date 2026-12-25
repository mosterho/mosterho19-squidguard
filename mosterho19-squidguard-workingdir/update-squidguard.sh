#!/bin/bash
# Unified SquidGuard Update Script
# Usage:
#   update-squidguard.sh             -> Render template, compile changed active DBs, fix perms, reload Squid (systemd watcher)
#   update-squidguard.sh --download  -> Download UT1 blacklists.tar.gz, extract, compile, fix perms, reload Squid (nightly cron/timer)
#   update-squidguard.sh --extract   -> Extract existing blacklists.tar.gz in db/, compile, fix perms, reload Squid (manual fallback)

set -euo pipefail

PROJECT_DIR="/opt/mosterho19-squidguard-workingdir"
HOST_DB_DIR="$PROJECT_DIR/squidguard/db"
HOST_TEMPLATE="$PROJECT_DIR/squidGuard.conf.template"
STATUS_LOG="$PROJECT_DIR/squidguard/web-update.log"
CONTAINER_NAME="squidguard"
CONTAINER_DB_DIR="/var/lib/squidguard/db"
CONTAINER_LOG_DIR="/var/log/squidguard"

MODE="${1:-reload}"

# Load .env if present (needed for EMAIL_ADDRESS during FTP download)
if [ -f "$PROJECT_DIR/.env" ]; then
    set -a
    # shellcheck disable=SC1091
    source "$PROJECT_DIR/.env"
    set +a
fi

run_update() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Starting SquidGuard update (mode: $MODE)..."

    # Step A: Optional Download from UT1 FTP
    if [ "$MODE" = "--download" ]; then
        cd "$HOST_DB_DIR"
        if [ -f blacklists.tar.gz ]; then
            mv blacklists.tar.gz blacklists-backup.tar.gz
        fi

        echo "Downloading blacklists.tar.gz from ftp.ut-capitole.fr..."
        if wget -nv --user=anonymous --password="${EMAIL_ADDRESS:-admin@example.com}" \
            ftp://ftp.ut-capitole.fr/pub/reseau/cache/squidguard_contrib/blacklists.tar.gz; then
            echo "Download of blacklists.tar.gz successful!"
            rm -f blacklists-backup.tar.gz
        else
            echo "WARNING: wget failed to download blacklists.tar.gz. Restoring backup if available..."
            if [ -f blacklists-backup.tar.gz ]; then
                mv blacklists-backup.tar.gz blacklists.tar.gz
            fi
            exit 1
        fi
    fi

    # Step B: Extract tarball if --download or --extract was requested
    if [ "$MODE" = "--download" ] || [ "$MODE" = "--extract" ]; then
        cd "$HOST_DB_DIR"
        if [ ! -f blacklists.tar.gz ]; then
            echo "ERROR: blacklists.tar.gz not found in $HOST_DB_DIR."
            exit 1
        fi
        echo "Extracting blacklists.tar.gz..."
        tar -xzf blacklists.tar.gz
        echo "Extraction successful."
    fi

    # Step C: Render squidGuard.conf inside container using container's WPAD_HOST and WPAD_PORT env vars
    docker exec -i "$CONTAINER_NAME" /bin/sh -c '
        sed -e "s|\${WPAD_HOST}|${WPAD_HOST}|g" -e "s|\${WPAD_PORT}|${WPAD_PORT}|g" > /etc/squidguard/squidGuard.conf &&
        ln -sf /etc/squidguard/squidGuard.conf /etc/squidguard/squidguard.conf
    ' < "$HOST_TEMPLATE"

    # Step D: Extract ONLY the active list paths from squidGuard.conf and compile if missing or newer
    ACTIVE_LISTS=$(docker exec "$CONTAINER_NAME" awk '/^[[:space:]]*(domainlist|urllist|expressionlist)[[:space:]]+/ {print $2}' /etc/squidguard/squidGuard.conf)

    NEEDS_COMPILE=0
    for rel_path in $ACTIVE_LISTS; do
        host_file="$HOST_DB_DIR/$rel_path"
        if [ -f "$host_file" ] && { [ ! -f "${host_file}.db" ] || [ "$host_file" -nt "${host_file}.db" ]; }; then
            echo "Needs compilation: $rel_path"
            NEEDS_COMPILE=1
        fi
    done

    if [ "$NEEDS_COMPILE" -eq 1 ]; then
        echo "Compiling active databases with squidGuard -C all..."
        docker exec "$CONTAINER_NAME" squidGuard -C all
    else
        echo "All active .db files are already up to date."
    fi

    # Step E: Fix ownership inside container for SquidGuard (proxy:proxy)
    echo "Fixing permissions inside container..."
    docker exec "$CONTAINER_NAME" chown -R proxy:proxy "$CONTAINER_DB_DIR" "$CONTAINER_LOG_DIR"

    # Step F: Keep whitelists writable by www-data (UID 33) and world-readable for proxy (UID 13)
    #mkdir -p "$HOST_DB_DIR/whitelists"
    #touch "$HOST_DB_DIR/whitelists/domains"
    chown -R 33:33 "$HOST_DB_DIR/whitelists"
    chmod 775 "$HOST_DB_DIR/whitelists"
    chmod 666 "$HOST_DB_DIR/whitelists/"*

    # Step G: Reload Squid without dropping active connections
    echo "Reconfiguring Squid..."
    docker exec "$CONTAINER_NAME" squid -k reconfigure

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Success! SquidGuard updated and reloaded."
}

# Log output to web-update.log (and also echo to terminal if run interactively)
if [ -t 1 ]; then
    run_update 2>&1 | tee "$STATUS_LOG"
else
    run_update > "$STATUS_LOG" 2>&1
fi

chown 33:33 "$STATUS_LOG"
