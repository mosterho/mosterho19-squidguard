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
        echo "--- Github clone to home directory and copy to /opt/mosterho19-squidguard-workingdir ---"
        cd $HOME
        sudo git clone -b wpad+c-icap+ClamAV+sslbump https://github.com/mosterho/mosterho19-squidguard
        sudo cp -r mosterho19-squidguard/mosterho19-squidguard-workingdir/ /opt/
        cd /opt/mosterho19-squidguard-workingdir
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
