#!/bin/bash
set -e

WORK_DIR="/opt/mosterho19-squidguard-workingdir"
HOST_DB_DIR="$WORK_DIR/squidguard/db"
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

    # 2. Extract ONLY the active list paths from the rendered squidGuard.conf and compile if needed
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

    # 3. Fix ownership inside container
    echo "Fixing permissions inside container..."
    docker exec "$CONTAINER_NAME" chown -R proxy:proxy "$CONTAINER_DB_DIR" "$CONTAINER_LOG_DIR"

    # Keep whitelists directory & domains file writable by www-data (UID 33) and world-readable for proxy
    chown -R proxy:proxy "$HOST_DB_DIR/whitelists"
    chmod 775 "$HOST_DB_DIR/whitelists"
    chmod 664 "$HOST_DB_DIR/whitelists/"*

    # 4. Reload Squid
    echo "Reconfiguring Squid..."
    docker exec "$CONTAINER_NAME" squid -k reconfigure

    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Success! SquidGuard updated and reloaded."
} >"$STATUS_LOG" 2>&1

chown 33:33 "$STATUS_LOG"
