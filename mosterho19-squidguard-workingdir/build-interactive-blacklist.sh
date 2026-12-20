#!/bin/bash
set -e
# Dynamically resolve the directory where this script lives
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

CONTAINER_NAME="squidguard" # Change to your container name
HOST_DB_DIR="$PROJECT_DIR/squidguard/db" # Change to your host mounted db path
CONTAINER_DB_DIR="/var/lib/squidguard/db"
CONTAINER_LOG_DIR="/var/log/squidguard"

echo "Checking for uncompiled or updated blacklist files..."

# Find domains, urls, or expressions files that lack a .db or are newer than their .db
while IFS= read -r -d '' file; do
    rel_path="${file#$HOST_DB_DIR/}"
    if [ ! -f "${file}.db" ] || [ "$file" -nt "${file}.db" ]; then
        echo "Compiling: $rel_path"
        docker exec "$CONTAINER_NAME" squidGuard -C "$rel_path"
    fi
done < <(find "$HOST_DB_DIR" -maxdepth 2 -type f \( -name "domains" -o -name "urls" -o -name "expressions" \) -size +0c -print0)

echo "Fixing permissions inside container..."
docker exec "$CONTAINER_NAME" chown -R proxy:proxy "$CONTAINER_DB_DIR" "$CONTAINER_LOG_DIR"

echo "Reconfiguring Squid..."
docker exec "$CONTAINER_NAME" squid -k reconfigure

echo "Done! SquidGuard updated successfully."
