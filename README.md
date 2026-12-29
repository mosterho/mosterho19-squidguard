# Squid and SquidGuard Running in Docker on Ubuntu Server (22.04.5 LTS / 26.04.1 LTS)

I realize that SquidGuard hasn't been maintained for some time, and the `squidguard.org` website is down. I have used [Diladele](https://www.diladele.com/websafety/) in the past—and while it offers a free small-business license—I wanted to build a straightforward, 100% open-source alternative without extra bells and whistles that simply works, plus enjoy a good technical challenge.

### Available Branches

| Branch                           | Version | Features Included                                                                                       |
| :------------------------------- | :-------| :------------------------------------------------------------------------------------------------------ |
| **`basic_squidguard`**           |   1.0   | Base Squid + SquidGuard + HTTPD block page server                                                       |
| **`wpad`**                       |   2.0   | Adds WPAD / PAC automatic proxy discovery for network browsers                                          |
| **`wpad+c-icap+ClamAV+sslbump`** |  3.2.3  | Adds Squid SSL Bump (`peek` / `splice` / `bump`), Root CA generation, and client certificate onboarding |

> *"The first 90 percent of the code accounts for the first 90 percent of the development time. The remaining 10 percent of the code accounts for the other 90 percent of the development time."* — Tom Cargill

* **GitHub Repository:** [mosterho/mosterho19-squidguard](https://github.com/mosterho/mosterho19-squidguard)
* **Docker Hub Images:** [mosterho19/squidguard](https://hub.docker.com/r/mosterho19/squidguard) | [mosterho19/c-icap](https://hub.docker.com/r/mosterho19/c-icap)


## Architecture Overview (4-Container Stack)

In the full **`wpad+c-icap+ClamAV+sslbump`** branch, Docker Compose orchestrates four containers on an internal bridge network:

1. **`squidguard` (Squid + SquidGuard + SSL Bump):** Listens on proxy port `3128`, intercepts and decrypts HTTPS traffic using your internal Root CA (`peek` / `splice` / `bump`), blocks blacklisted domains via SquidGuard, and forwards HTTP/HTTPS payloads over ICAP.
2. **`c-icap` (`mosterho19/c-icap` ICAP Server):** Listens internally on port `1344`, inspects decrypted webpage headers and HTML bodies for keyword rules (`srv_content_filtering`), and hands file downloads off to ClamAV (`virus_scan`).
3. **`clamav` (`clamav/clamav` Antivirus Daemon):** Runs `clamd` (`3310`) and `freshclam` with a persistent signature volume (`clamav_db`) and shared scan volume (`scan_tmp`) for real-time malware scanning.
4. **`httpd` (`php:8-apache` Web Server):** Listens on port `80` to serve WPAD/PAC auto-discovery files (`wpad.dat` / `proxy.pac`), Bootstrap block pages, `manage.php` filter administration, and one-click client certificate onboarding files (`rootCA.crt` and `install-proxy-cert.ps1`).


### Traffic Flow Diagram

```text
[Client Browser / PC]
       │
       ├── 1. Auto-Discovery (Port 80) ──► [httpd Container]
       │                                      ├─ Serves wpad.dat / proxy.pac
       │                                      ├─ Hosts rootCA.crt & .ps1 installer
       │                                      └─ Renders Bootstrap block pages
       │
       └── 2. Web Traffic (Port 3128) ───► [squidguard Container]
                                              ├─ SSL Bump: Peek SNI
                                              │     ├─ Pinned/Bank Sites ──► Splice (Bypass) ──► [Internet]
                                              │     └─ Standard HTTPS ─────► Decrypt (Bump)
                                              │                                    │
                                              ▼                                    ▼
                                       [SquidGuard URL Filter] ◄───────────────────┘
                                              ├─ Blacklisted Domain ──► 302 Redirect to [httpd]
                                              └─ Allowed Domain
                                                       │
                                                       ▼ (ICAP Port 1344)
                                              [c-icap Container]
                                                ├─ 1. Content Filter (Keyword/HTML scan)
                                                └─ 2. Virus Scan ──► [clamav Container (Port 3310)]
                                                                        ├─ Infected ──► 403 Block Page
                                                                        └─ Clean ─────► Deliver to Client
```


### Notes

1. 1. Please don't perform a `docker pull` directly from a terminal session or the Docker Hub website, as `mosterho19/squidguard` and `mosterho19/c-icap` are designed to run together via Docker Compose rather than as standalone containers. Follow this guide and use the bash scripts from the GitHub repository to build and configure the stack.
2. **UPDATE (28 Nov 2026):** Added branch `'wpad'` — updated scripts to prompt interactively for configuration values (instead of manually editing `.env` and `docker-compose.yml`) and enabled WPAD automatic proxy discovery.
3. **UPDATE (9 Dec 2026):** Added branch `'wpad+c-icap+ClamAV+sslbump'` — enabled Squid SSL Bump (`peek`, `splice`, and `bump`), automated Root CA/client certificate generation, and updated the Bootstrap block page with `rootCA.crt` and Windows PowerShell auto-installer downloads.
4. **UPDATE (27 Dec 2026):** Added web page `manage.php` to update blacklist groups and whitelist, created systemd jobs to automate nightly blacklist updates, and published pre-built `mosterho19/c-icap` on Docker Hub to eliminate local image builds during setup.
5. If screenshots do not render on Docker Hub, view the README directly in the [GitHub repository](https://github.com/mosterho/mosterho19-squidguard).

> **Disclaimer:** AI assistance was used to review and enhance custom scripts and configurations (such as interactive prompts, file/directory existence checks, and ICAP/SSL Bump wiring), built on top of the core architecture and scripts written by the author.


## Quick Start Install Guide

1. **Prepare Ubuntu Server:** Install Ubuntu Server, apply the latest updates, and install Docker Compose along with the prerequisite packages (a reboot may be required).
2. **Plan DNS / DHCP Records:** Identify the DNS (`A` / `CNAME`) and/or DHCP Option 252 records needed for `wpad` and `proxy` on your network.
3. **Clone the Repository:** Download the `wpad+c-icap+ClamAV+sslbump` branch from GitHub and copy `mosterho19-squidguard-workingdir` to `/opt/`.
4. **Review Configuration Files (Optional):** Review `squid.conf` (such as `no_bump_domains` and `dns_nameservers`) or `generate-certificates.sh` if you want to customize defaults; otherwise, all scripts prompt interactively during setup.
5. **Create Docker Containers and Generate Certificates:** Run `sudo bash install-step-one.sh` to configure `.env`, generate your Root CA and server/client certificates, and pull/create all four containers (`mosterho19/squidguard`, `mosterho19/c-icap`, `clamav/clamav`, and `php:8-apache`).
6. **Build Blacklists & Start the Stack:** Run `sudo bash install-step-two.sh` to download and compile the SquidGuard blacklists and launch all services.
   * *Note:* See the **Issues** section if the blacklist download from either upstream site fails.
7. **Verify All Containers Are Running:** Run `sudo docker compose ps` to confirm `clamav` (`healthy`), `c-icap` (`healthy`), `squidguard` (`Up`), and `httpd` (`Up`) are active *(allow 1–2 minutes on first boot for ClamAV to finish loading virus definitions)*.
8. **Download & Install `rootCA.crt` on Client PCs:** Browse to `http://wpad/` or `http://<yourIP>` on your client machines to download and manually install **`rootCA.crt`** (or run the **`install-proxy-cert.ps1`** Windows auto-installer).
9. **Apply DNS / DHCP Records:** If you waited to add your `wpad` and `proxy` DNS/DHCP entries, create them now.
10. **Open a Browser and Confirm Functionality** Open a new browser window and confirm the blacklist web page appears, along with the `c-icap` block page.


## Prepare Ubuntu Server

1. Install **Ubuntu Server 22.04.5 LTS** or **26.04.1 LTS** (preferred). My test VM runs on VMware Workstation with **8 GB RAM**, **1 processor / 4 cores**, and **50 GB disk**.
   * Accept the defaults during installation (enter your name, server name, username, etc.), **except be sure to check the box to install `openssh-server`**.
2. To connect to the VM from Windows, I recommend using **PuTTY** (or Windows Terminal) over SSH so you can easily scroll back through command outputs and copy/paste.
3. Copy and paste the following commands into your terminal session:
   * *Note:* You may see prompts for *"Daemons using outdated libraries"* and selecting your timezone.

   ```bash
   sudo apt update && \
   sudo apt full-upgrade -y && \
   sudo apt install docker.io docker-buildx docker-compose-v2 unzip net-tools tree -y && \
   sudo dpkg-reconfigure tzdata && \
   ip a && \
   echo 'End of updates to system... If you received a message that you should reboot the system, you should do that now.'
   ```

4. *(Optional)* If you are running on VMware, install VMware's guest tools:

   ```bash
   sudo apt install -y open-vm-tools
   ```

5. Once the system has rebooted and is back online, log in with your regular username and password so you are at your `user@server:~$` prompt.

## Plan DNS / DHCP Records

1. Explaining full DNS/BIND or DHCP server administration is beyond the scope of this guide. If you already have a live proxy on your network, you can wait until the end of this setup before updating these records to minimize downtime during cutover.
2. Add at least three entries to your **DNS forward lookup zone**:
   * **`A` record** for the new Ubuntu proxy server (e.g., `ubuntu-proxy.yourdomain.local` -> `192.168.x.x`)
   * **`CNAME` (or `A`) record** for **`proxy`** pointing to the new server
   * **`CNAME` (or `A`) record** for **`wpad`** pointing to the new server
3. If you maintain a **DNS reverse lookup zone**, add a matching **`PTR` record** for the new server's IP address.
4. *(Optional)* If your network uses **DHCP for WPAD discovery** instead of DNS, configure **DHCP Option 252** to point to `http://yourdomain.local`.


## Clone the Repository

1. Make sure you are in your `/home/<user>` directory on the Ubuntu server, then run the following commands (include `sudo`!):

   ```bash
   cd $HOME &&
   sudo git clone -b wpad+c-icap+ClamAV+sslbump https://github.com/mosterho/mosterho19-squidguard &&
   sudo cp -r mosterho19-squidguard/mosterho19-squidguard-workingdir/ /opt/ &&
   cd /opt/mosterho19-squidguard-workingdir
   ```

2. This clones the `wpad+c-icap+ClamAV+sslbump` branch into a `mosterho19-squidguard` folder in your home directory (owned by `root`), including this `README.md` and documentation screenshots. All Docker Compose files, `c-icap` configs, Squid/SquidGuard templates, and helper bash scripts live inside `mosterho19-squidguard-workingdir`.
3. The second and third commands copy `mosterho19-squidguard-workingdir` into `/opt/` and switch your working directory there.

   ![Pic of Initial git clone](./Documentation/screen_caps/squid_initial_copy_folder.jpg)

4. Because the compressed blacklist archive (`blacklists.tar.gz`) exceeds GitHub's standard file size limits, the compiled SquidGuard database files are not included in the repo—`install-step-two.sh` downloads and builds them automatically later.
5. Run the following command to inspect the directory layout (the exact file count may vary as updates are added):

   ```bash
   tree -L 3
   ```

   ![Pic of server home folder structure](Documentation/screen_caps/squid_initial_tree.jpg)


## Review Configuration Files (Optional)

1. You **may** need to make changes to `squid.conf` and `squidGuard.conf.template`, though these should be the only files that might require manual edits.
2. When editing files, make sure you are inside `/opt/mosterho19-squidguard-workingdir` and **not** in your home folder's cloned copy (`~/mosterho19-squidguard/...`).
3. Below is an overview of the key files and directories inside `mosterho19-squidguard-workingdir`:
   * **`squid.conf`** — The default Squid config has over 9,000 lines; this is a condensed ~150-line version containing the active directives needed for SquidGuard, ICAP, and SSL Bump. You may want to review the `no_bump_domains` ACL if specific banking sites or apps break under HTTPS inspection *(note: you do not need the commented-out `dns_nameservers` line unless you use an internal Intranet DNS server)*.
   * **`squidGuard.conf.template`** — Template used to generate `squidGuard.conf` at container startup. Pre-configured with `localnet` ACLs, a whitelist, and blacklists for `ads`, `adult`, and `malware`. Instructions on adding or removing categories are further down in this document.
   * **`generate-certificates.sh`** — Generates the Root CA, server certificate, and client `.p12` bundle for SSL Bump, and publishes `rootCA.crt` for client downloads. It is called automatically when you run `install-step-one.sh`.
   * **`install-step-one.sh`** — Prompts for your domain, WPAD/proxy hostnames, email address, and SSL certificate details, creates `.env`, runs `generate-certificates.sh`, builds `c-icap`, and creates all four containers. *(Please enter a legitimate email address when prompted, as the upstream blacklist FTP server uses it for anonymous login etiquette.)*
   * **`install-step-two.sh`** — Downloads the blacklists, compiles the SquidGuard binary `.db` files, and starts the full stack. The only prompt is *"Are you ready?"*. Compiling large categories (like `adult`) can take 1–2 minutes and may appear paused while building.
   * **`c-icap/`** — Contains the configuration files (`c-icap.conf`, `srv_content_filtering.conf`, and `virus_scan.conf.template`) mounted into the `mosterho19/c-icap` container for HTML content filtering and ClamAV virus scanning, along with the reference `Dockerfile` used to build the image.
   * **`squidguarderrors/`** — Web root served by the `httpd` container, containing the Bootstrap block page (`index.html`), the blacklist/whitelist management page (`manage.php`), `rootCA.crt`, and the Windows PowerShell certificate auto-installer (`install-proxy-cert.ps1`).
   * **Helper `.sh` scripts** — You should not need to manually edit any `.sh` files, as they read your environment variables from `.env` generated during `install-step-one.sh`.


## Create Docker Containers and Generate Certificates

1. Make sure you are inside `/opt/mosterho19-squidguard-workingdir` and have `sudo` privileges.
2. Run the setup script:

   ```bash
   sudo bash install-step-one.sh
   ```

3. Answer the interactive prompts for your domain name, WPAD/proxy hostnames, email address, and SSL certificate details.
4. The script automatically runs `generate-certificates.sh` to create your internal Root CA (`rootCA.crt`), Squid SSL Bump bundle (`squidCA.pem`), server certificate, and a client `.p12` certificate bundle (which can be used in the future for certificate-based client proxy authentication instead of usernames and passwords).
   * *Note: The root certificate is necessary on every PC to perform SSL bump.* 

   ![Pic of successful step one](Documentation/screen_caps/squid_install_stepone_first.jpg)
5. The script creates the `.env` file, pulls all four pre-built images (`mosterho19/squidguard`, `mosterho19/c-icap`, `clamav/clamav`, and `php:8-apache`), and creates the containers:


   ![Pic of successful step one](Documentation/screen_caps/squid_install_stepone_secondA.jpg)

6. At the end, the script displays `sudo docker compose ps -a` showing all four containers in the **`Created`** state:

   ![Pic of successful step one](Documentation/screen_caps/squid_install_stepone_third.jpg)

## Build Blacklists & Start the Stack

1. Run the second installation script:

   ```bash
   sudo bash install-step-two.sh
   ```

2. Answer **`y`** to the single confirmation prompt (*"Are you ready?"*).

3. A series of commands will run, but without too much output to the terminal. Docker Compose starts the stack. **It may take 1–2 minutes on first startup** for `clamav` to finish loading virus definitions and become `healthy` before `c-icap` and `squidguard` start.

4. If the `blacklists.tar.gz` download from `ftp.ut-capitole.fr` succeeds, the script compiles the SquidGuard binary `.db` files.
   * *Note:* The terminal may appear paused while compiling large categories (for example, the `adult` blacklist can take up to 90 seconds to build).

5. If the primary download from `ftp.ut-capitole.fr` fails, `install-step-two.sh` automatically falls back to downloading a backup `blacklists.tar.gz` archive from Microsoft Azure.

6. Example screenshot when the primary `ftp.ut-capitole.fr` download fails:

   ![Pic of unsuccessful blacklist download](Documentation/screen_caps/Docker-update-blacklist-failed.jpg)

8. Once the blacklist files are downloaded and compiled, your results will look similar to this:

   ![Tree view of folder structure](Documentation/screen_caps/squid_install_steptwo_finished.jpg)

9.  Perform the following; you should see the following screen capture:

   ```bash
   tree -L 3
   ```
   
   ![Screen capture after successful install-step-two.sh](./Documentation/screen_caps/squid_install_steptwo_fourth_tree.jpg)

## Verify All Containers Are Running

1. Confirm that all four containers (`clamav`, `c-icap`, `squidguard`, and `httpd`) are up and healthy:

   ```bash
   sudo docker compose ps -a
   ```

   ![Post install confirmation 1](Documentation/screen_caps/squid_install_post_install_running.jpg)

2. Verify that **SquidGuard** initialized cleanly by checking its log directly from the host:

   ```bash
   sudo docker compose exec squidguard tail /var/log/squidguard/squidGuard.log
   ```

   ![Post install confirmation 2](Documentation/screen_caps/squid_install_post_install_running_2.jpg)
   * Confirm the last line reads **`squidguard ready for requests`**.

3. You can also open an interactive shell inside the `squidguard` container using either of these commands:

   ```bash
   bash access-docker-container.sh
   ```
   *or*
   ```bash
   sudo docker compose exec squidguard bash
   ```
	Your prompt will change to something like `root@d36c...:/#` (where `d36c...` is the container ID).
	
	Run the following:

	```bash
	tail /var/log/squidguard/squidGuard.log
	```

	to confirm `squidguard ready for requests`, or run standard Linux diagnostics (`top`, `df`, etc.). Type `exit` when finished.

4. **Permission Note for `squidguard/db`:** If you inspect the full `squidGuard.log`, you may see benign errors near the top from initial startup, followed by success messages at the bottom. If SquidGuard fails to load databases, check permissions on the Ubuntu host inside `/opt/mosterho19-squidguard-workingdir/squidguard/db`: directories should be **`755`**, files **`666`**, and ownership **`proxy:www-data`** (`13:33`).

5. **Verify `c-icap`, ClamAV, and SSL Bump End-to-End:** Run the following tests from the Ubuntu server to confirm that HTTPS decryption, keyword filtering, and ClamAV virus scanning are all active:

   * **Test Encrypted HTTPS Content Filtering (`c-icap`):**
     ```bash
	 cd /opt/mosterho19-squidguard-workingdir 
	 sudo curl -i --compressed --output - --cacert ./certs/rootCA.crt -x http://localhost:3128 https://example.com
     ```
     *(Should return **`HTTP/1.1 403 Forbidden`** with `Server: C-ICAP` after decrypting `https://example.com` and matching `"Example Domain"`.)*

   * **Test ClamAV Antivirus Scanning (`virus_scan`):**
     ```bash
	 HOST_IP=$(hostname -I | awk '{print $1}')
	 curl -i --compressed --output - -x http://localhost:3128 -H "Cache-Control: no-cache" "http://${HOST_IP}/eicar.txt"
     ```
     *(Should return **`HTTP/1.1 403 Forbidden`** from `C-ICAP/0.5.10 Antivirus service`.)*

   * **Check `c-icap` & ClamAV Logs:**
     ```bash
     sudo docker exec c-icap tail -n 10 /var/log/c-icap/server.log
     sudo docker exec c-icap tail -n 10 /var/log/c-icap/access.log
     ```
     *(If the above `Test ClamAV Antivirus Scanning` commands were run, should return **`VIRUS DETECTED: Eicar-Test-Signature`** from `C-ICAP/0.5.10 Antivirus service`.)*


## Download & Install `rootCA.crt` on Client PCs

1. Open any browser on a client PC and navigate to **`http://wpad`** (or **`http://wpad.<yourdomain>`** or **`http://<yourIP>`**).
2. Choose your preferred installation method from the onboarding card:
   * **Windows (Automated):** Download **`install-proxy-cert.ps1`**, right-click the file, and select **Run with PowerShell** to silently install the Root CA into the Local Machine Trusted Root store and configure Firefox automatically.
   * **Manual (`rootCA.crt`):** Download **`rootCA.crt`** and import it into your operating system's **Trusted Root Certification Authorities** store (see the on-page instructions for Windows, macOS, and Linux).
   * **Anti-virus:** Your antivirus may block running the automated install of the certificate. Using the manual method should work.
3. Close and reopen all browser windows so the new Root CA trust settings take effect.

## (Optional) Test Functionality of the Proxy Before Cutover
1. If you want to test the proxy before changing DNS and/or DHCP records, perform the following:
   * **Windows:** Open **Settings -> Network & internet -> Proxy** in the **Manual proxy setup** box click on **Set up**. Click on the `Use a proxy server` button to change from **off** to **on**, enter the `IP address` of the proxy server and `3128` as the port, then click **Save**.
   * For convenience keep the **Proxy** system window open for now.
2. Open a new browser window and navigate to a blacklisted website. You should see the custom block page:

   ![Results of opening a browser and successfully blocking a site](Documentation/screen_caps/squid_install_post_install_squidguarderror_wpad.jpg)

## Apply DNS / DHCP Records
1. Apply any DNS and DHCP records using their respective settings. These were determined in the **Plan DNS / DHCP Records** section above.

## Open a Browser and Try It ;-)
1. If you tested the proxy using the optional steps above, click on the `Use a proxy server` button from **On** to **Off**, then click **Save**.
2. Configure your client device for **WPAD automatic proxy discovery**:
   * **Windows:** Open **Settings -> Network & internet -> Proxy** and turn **Automatically detect settings** **On** (leave *Use setup script* and *Manual proxy setup* off).
   * **Firefox:** Open **Settings -> General -> Network Settings** and select **Auto-detect proxy settings for this network** *(do not use "Use system proxy settings" unless Firefox is configured to import Windows enterprise roots)*.
3. Open a new browser window (do not just open a tab; this is necessary for the above changes to take effect) and navigate to a blacklisted website. You should see your custom block page:

   ![Results of opening a browser and successfully blocking a site](Documentation/screen_caps/squid_install_post_install_squidguarderror_wpad.jpg)

4. Open `https://example.com` to test HTTPS content inspection in c-icap. You should see the default c-icap block page.

    ![Results of opening browser to https://example.com](Documentation/screen_caps/squid_install_post_install_cicap_confimation.jpg)

## How to Update the Blacklist or Whitelist

1. **Automatic Nightly Updates:** The `install-step-two.sh` script builds a systemd timer `squidguard-nightly-update` to update the blacklists from the `ftp.ut-capitole.fr` site. The default is to run the update nightly at 2:00am. 
   * The days of the week and time can be changed by running `sudo bash build-blacklist-systemd-job.sh` and following the prompts.
2. **Add or Remove Blacklist Categories (`squidGuard.conf.template`):**
   * Open a web browser and enter the following URL:
     * **`http://wpad/manage.php`** or **`http://wpad.<yourdomain>/manage.php`** or **`http://<yourIP>/manage.php`**
   * Select and/or deselect checkboxes from the blacklist categories to block or unblock. (the default install includes `ads`, `adult`, and `malware`).
   * Press the `Save & Rebuild Databases` button and squidguard will compile the databases (.db files). This can take a couple minutes, depending on the category selected.
   * Optionally, press the `Refresh Status` button to see the progress of the rebuild.
   * The following screen capture is the result of a successful build:

![Manage.php Example 1](Documentation/screen_caps/manage-example1.jpg)

3. **Update the Whitelist:**
   * Utilizing the same `http://wpad/manage.php` web page, enter the websites to be whitelisted in the text box. 
   * Press the `Save & Rebuild Databases` button. This will perform the same rebuild process as updating the blacklist categories.
   * Press the `Refresh Status` button to see the progress of the rebuild.

## Additional Helpful Scripts

1. **`access-docker-container.sh`** — Opens an interactive terminal shell inside the currently running `squidguard` container.
   * From here, commands such as `top`, `df`, `tail /var/log/squid/access.log` and so forth can be run to access additional information about the Docker Squid session.
2. Certain commands can be run from a terminal session without accessing the docker session itself. The following can be run to check the status on clamav: `sudo docker compose logs clamav`
3. **`generate-certificates.sh`** — Invoked automatically by `install-step-one.sh`, or can be run standalone later if you need to rotate your Root CA or issue new client `.p12` certificates.
4. **[`build_cron_job.md`](./build_cron_job.md)** — Documents several methods for scheduling a nightly cron job or systemd timer to update the blacklists automatically.
   * *Note:* If the upstream download from `ftp.ut-capitole.fr` temporarily fails during a scheduled run, the job will log an error even when your cron/systemd configuration is completely valid.


## Issues

1. **Resetting / Uninstalling a Test Installation:**
   If you make a configuration mistake or want to wipe everything and start fresh, you can run the included `uninstall.sh` script (or follow the manual steps below):

   ```bash
   sudo bash /opt/mosterho19-squidguard-workingdir/uninstall.sh
   ```

   * **What `uninstall.sh` cleans up automatically:**
     * Backs up/copies certificates from `/opt/mosterho19-squidguard-workingdir/certs` to your `$HOME/mosterho19-squidguard-certs-backup` (in case they're needed).
     * Stops and removes all Docker containers, networks, and volumes (`docker compose down -v`).
     * Disables and removes systemd jobs created, then reloads `systemd`.
     * Deletes `/opt/mosterho19-squidguard-workingdir` and `~/mosterho19-squidguard`.
   * **Client PC Cleanup (Manual):** On any Windows PC where you installed the proxy certificate, open **Manage computer certificates** (`certlm.msc`) -> **Trusted Root Certification Authorities**, locate the certificate matching your Organization (*Issued To*) name, and delete it. *(Be careful **not** to delete any built-in OS certificates.)*

## Next Steps for this Project

- [x] **Automate nightly blacklist updates** via a systemd timer `squidguard-nightly-update.timer` (both on the Ubuntu host and within the Docker container).
  * See **Additional Helpful Scripts** above and [`build_cron_job.md`](./build_cron_job.md) for installation instructions.
- [x] **Autostart containers on server reboot.**
  * Updated Bash scripts to use Docker Compose (`restart: unless-stopped` / Docker service auto-recovery) so services in `docker-compose.yml` restart automatically after a crash or system reboot.
- [x] **Enable WPAD autodiscovery** *(Added Nov 28, 2026)*.
- [x] **Enable `c-icap` for deeper webpage inspection** *(Added Dec 9, 2026)*.
- [x] **Provide SSL Bump support** for encrypted `c-icap` inspection and include a one-click `rootCA.crt` installation for client PCs *(Added Dec 9, 2026)*.
- [x] **Build a web management UI** featuring blacklist categories with checkboxes to easily select, install, or remove categories.
- [ ] **Package as a `.deb` installer** for streamlined deployment on Ubuntu.
- [ ] **Deploy on Microsoft Azure** using the current architecture (Ubuntu Server VM + Docker Compose).
- [ ] **Convert into a self-contained Docker application** (eliminate host-level Ubuntu volume dependencies so everything runs cleanly out of the box).
