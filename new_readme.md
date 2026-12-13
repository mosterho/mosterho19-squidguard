# Squid & SquidGuard in Docker on Ubuntu Server

An open-source web filtering and security proxy gateway built around **Squid** and **SquidGuard** for **Ubuntu Server** (`22.04.5 LTS` and `26.04.1 LTS`).

> **Note:** This `main` branch serves as a project landing page only and does not contain deployment files. Do **not** clone `main` or run `docker pull` directly—select one of the deployment branches below to view its setup guide and installation files.

* **Docker Hub:** Search for **`mosterho19/squidguard`** on Docker Hub

---

## Choose Your Deployment Branch

### 1. [`basic_squidguard`](../../tree/basic_squidguard) — Lightweight Domain Filtering
* **Setup Guide:** [View `basic_squidguard` README.md](../../blob/basic_squidguard/README.md)
* **Containers:** Squid + SquidGuard, Apache (`httpd`) block page server
* **Client Setup:** Manual proxy IP/port or PAC file
* **Best For:** Fast URL/domain blocking with minimal resource usage and zero certificate management.

### 2. [`wpad`](../../tree/wpad) — Zero-Touch Proxy Auto-Discovery
* **Setup Guide:** [View `wpad` README.md](../../blob/wpad/README.md)
* **Containers:** Squid + SquidGuard, Apache (`httpd`) serving `wpad.dat` / `proxy.pac`
* **Client Setup:** Automatic proxy discovery (*"Automatically detect settings"*)
* **Best For:** Home labs and small offices wanting effortless browser onboarding without inspecting HTTPS traffic.

### 3. [`wpad+c-icap+ClamAV+sslbump`](../../tree/wpad%2Bc-icap%2BClamAV%2Bsslbump) — Full Security & Inspection Stack *(Recommended)*
* **Setup Guide:** [View `wpad+c-icap+ClamAV+sslbump` README.md](../../blob/wpad%2Bc-icap%2BClamAV%2Bsslbump/README.md)
* **Containers:** Squid + SquidGuard + SSL Bump, `c-icap`, `ClamAV`, Apache (`httpd`)
* **Client Setup:** WPAD auto-discovery + one-click Root CA onboarding (`rootCA.crt` or PowerShell script)
* **Best For:** Full HTTP and HTTPS inspection, HTML keyword filtering, and real-time ClamAV malware scanning on downloads.
