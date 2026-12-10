# Automate Blacklist Updates (CRON Job or systemd Timer)

You can automate SquidGuard blacklist updates using either a traditional **root CRON job** or a **`systemd` service and timer** (recommended for Ubuntu Server, as it integrates with `journalctl` logging and includes a setup script).

---

## Option 1: Using a `systemd` Service & Timer (Recommended)

An interactive helper script is included to configure and enable the `systemd` timer for you.

1. Switch to the working directory and run the setup script with `sudo`:
   ```bash
   cd /opt/mosterho19-squidguard-workingdir && sudo bash build-blacklist-systemd-job.sh
   ```

2. Follow the interactive prompts to choose:
   * Which **days of the week** to run the update
   * Which **hour of the day** to run the update
   * Whether to **run the update immediately** after creating the timer

### Useful `systemd` Monitoring Commands

* **Check when the timer last ran and when it runs next:**
  ```bash
  systemctl list-timers squidguard-update.timer
  ```

* **View update logs with automatic timestamps:**
  ```bash
  sudo journalctl -u squidguard-update.service
  ```

---

## Option 2: Using a Root CRON Job

If you prefer `cron` over `systemd`, follow these steps:

### Step 1: Set Script Permissions

Ensure all `.sh` scripts in `/opt/mosterho19-squidguard-workingdir` have the executable bit set:

```bash
cd /opt/mosterho19-squidguard-workingdir && sudo chmod 755 /opt/mosterho19-squidguard-workingdir/*.sh
```

### Step 2: Choose One Installation Method

All three examples below schedule the update for **2:00 AM every Wednesday and Saturday** (`0 2 * * WED,SAT`) and log output to `/var/log/update-blacklist.log`:

* **Method A — Edit `root`'s crontab interactively:**
  Run `sudo crontab -e` *(be sure to include `sudo` so the job runs as `root`)* and add this line to the bottom of the file:
  ```cron
  0 2 * * WED,SAT (/opt/mosterho19-squidguard-workingdir/update-blacklist.sh && echo "\$(date): Job completed successfully") >> /var/log/update-blacklist.log 2>&1
  ```

* **Method B — Append to `root`'s crontab via a one-line command:**
  ```bash
  (sudo crontab -l 2>/dev/null; echo '0 2 * * WED,SAT (/opt/mosterho19-squidguard-workingdir/update-blacklist.sh && echo "\$(date): Job completed successfully") >> /var/log/update-blacklist.log 2>&1') | sudo crontab -
  ```

* **Method C — Drop a job file into `/etc/cron.d/`:**
  ```bash
  echo '0 2 * * WED,SAT root (/opt/mosterho19-squidguard-workingdir/update-blacklist.sh && echo "\$(date): Job completed successfully") >> /var/log/update-blacklist.log 2>&1' | sudo tee /etc/cron.d/squidguard-update > /dev/null
  ```

* **Verify CRON logs:**
  ```bash
  tail -n 25 /var/log/update-blacklist.log
  ```
