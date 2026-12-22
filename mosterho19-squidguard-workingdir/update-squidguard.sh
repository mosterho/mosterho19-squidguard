#!/bin/bash
set -e

WORK_DIR="/opt/mosterho19-squidguard-workingdir"
HOST_DB_DIR="$WORK_DIR/squidguard/db/blacklists"
HOST_TEMPLATE="$WORK_DIR/squidGuard.conf.template"
STATUS_LOG="$WORK_DIR/squidguard/web-update.log"
CONTAINER_NAME="squidguard"
CONTAINER_DB_DIR="/var/lib/squidguard/db"
CONTAINER_LOG_DIR="/var/log/squidguard"

{
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Watcher triggered. Updating SquidGuard..."

    # 1. Render squidGuard.conf inside container using container's WPAD_HOST and WPAD_PORT env vars
    docker exec -i "$CONTAINER_NAME" /bin/sh -c '
        sed -e "s|\${WPAD_HOST}|${WPAD_HOST}|g" -e "s|\${WPAD_PORT}|${WPAD_PORT}|g" > /etc/squidguard/squidGuard.conf &&
        ln -sf /etc/squidguard/squidGuard.conf /etc/squidguard/squidguard.conf
    ' <"$HOST_TEMPLATE"

    # 2. Compile only missing or updated .db files (covers both whitelists/ and blacklists/<cat>/)
    while IFS= read -r -d '' file; do
        rel_path="${file#$HOST_DB_DIR/}"
        if [ ! -f "${file}.db" ] || [ "$file" -nt "${file}.db" ]; then
            echo "Compiling: $rel_path"
            docker exec "$CONTAINER_NAME" squidGuard -C "$rel_path"
        fi
    done < <(find "$HOST_DB_DIR" -maxdepth 3 -type f \( -name "domains" -o -name "urls" -o -name "expressions" \) -size +0c -print0)

    # 3. Fix ownership inside container
    echo "Fixing permissions inside container..."
    docker exec "$CONTAINER_NAME" chown -R proxy:proxy "$CONTAINER_DB_DIR" "$CONTAINER_LOG_DIR"

    # 4. Reload Squid without dropping active connections
    echo "Reconfiguring Squid..."
    docker exec "$CONTAINER_NAME" squid -k reconfigure

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Success! SquidGuard updated and reloaded."
} >"$STATUS_LOG" 2>&1

# Ensure www-data (UID 33) can still write to the status log
chown 33:33 "$STATUS_LOG"
