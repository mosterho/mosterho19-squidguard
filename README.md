# Squid and Squidguard running in Docker on a Ubuntu server (version 22.04.5 LTS or 26.04.1 LTS)
### I realize that squidGuard hasn't been maintained for some time, and the squidguard.org website is down. I have used [Diladele](https://www.diladele.com/websafety/) in the past. As of 2 Dec 2026 it has a free small business license... but I wanted to offer this very basic freeware without a lot of bells and whistles that simply works... plus I like a technical challenge every now and then.
### There are five versions of this application: 
<ul>
<li>The 'main' branch contains script to create a basic squidguard application server. 
<li>The 'wpad' branch was created from the 'main' branch, but contains script to take advantage of automatic proxy discovery in a user's network and browser. 
<li>The 'wpad+c-icap' branch was, in turn, created from the 'wpad' branch; it is currently to setup for c-icap. 
<li>The 'wpad+c-icap+ClamAV' branch was, in turn, created from the 'wpad+c-icap' branch. As the name implies, ClamAV was added to this branch. 
<li>And finally The 'wpad+c-icap+ClamAV+sslbump' branch was created from the 'wpad+c-icap+ClamAV' branch. SSL Bump code and client certificates are created here.
</ul>

> "The first 90 percent of the code accounts for the first 90 percent of the development time. The remaining 10 percent of the code accounts for the other 90 percent of the development time." — Tom Cargill

### Note that my Docker profile is "mosterho19" and github is "mosterho". My Docker repository can be [found here (Docker)](https://hub.docker.com/repository/docker/mosterho19/squidguard/general). Source code in github can be [found here (github)](https://github.com/mosterho/mosterho19-squidguard/tree/main).

### Notes
<ol>
<li>Please don't perform a Docker pull directly from a terminal session or the Docker website, it won't work as a standalone. Follow this document and use the bash files from the github repository to help build the application for you. 
<li>UPDATE: 2 Nov 2026 Removed all references to using a home folder to run the server scripts, but still referenced when doing certain downloads.
<li>UPDATE: 3 Nov 2026  /usr/src may not the correct place to put scripts. All references changed from /usr/src to /opt.
<li>UPDATE: 4 Nov 2026 Changes in bash files to perform a simple git download on the Ubuntu server. References to downloading a zip file from github.com website using the green "code" button were removed.
<li>UPDATE: 10 Nov 2026 Automatically restart the containers after system reboot using docker compose and yaml file. Updates made to several bash files to use docker compose.
<li>UPDATE: 28 Nov 2026 Add branch 'wpad' -- change scripts to prompt for values rather than manually changing things like .env file, docker-compose.yml, etc. Updated to use  WPAD network proxy setting "Automatically Detect Settings" button, rather than need "use setup scripts" or "manual proxy setup".
<li>UPDATE: 5 Dec 2026 Add branch 'wpad+c-icap -- Add and alter scripts to enable c-icap, but currently without SSL bump (future enhancement).
<li>UPDATE: 7 Dec 2026 Add branch 'wpad+c-icap+ClamAV -- Add and alter scripts to enable ClamAV, still without SSL bump (future enhancement).
<li>UPDATE: 9 Dec 2026 Add branch 'wpad+c-icap+ClamAV+sslbump -- Add and alter scripts to enable SSL bump, including peek and splice.
<li>If you don't see any pictures in the Docker repository, try the README in the Github repository link.
</ol>
<li>Disclaimer: Google.com/ai was used to check and enhance code that I wrote, but not the basics of the script (e.g., help with prompts, added checks for folders and files that may or may not exist, etc.)
[github repository here](https://github.com/mosterho/mosterho19-squidguard/tree/main)

## Quick Start Install Guide
<ol>
<li>Install Ubuntu server, latest updates, and Docker with additional packages... and will possibly require a reboot.
<li>Ensure you know what DNS/BIND and/or DHCP entries are required for implementation (A and CNAME records, etc.)
<li>Download the git repository to the server.
<li>Make any neccessary changes to files (note: generate-certificates.sh is the only one that <mark>requires</mark> manual changes at this time. squid.conf may need changes, but the others should work as-is). 
<li>Create certificates by running "generate-certificates.sh"
<li>Pull Docker images by running "sudo bash install-step-one.sh"
<li>Setup Squid and Squidguard by running "sudo bash install-step-two.sh"
<ul><li>See the "ISSUES" section if the wget download from either of two blacklist download sites don't work</li></ul>
<li>Confirm squid, squidguard, and httpd are running in the Docker session.
<li>If you waited to create the DNS/BIND and DHCP entries do this now.
</ol>

## Install Ubuntu server.
<ol>
<li>Install Ubuntu server 22.04.5 LTS or 26.04.1 LTS (preferred). Mine is on VMware Workstation, 8GB of memory with 1 processor/4 core and 50Gb of disk. 
	<ul>
	<li>Accept defaults during install, enter your name, the name of the server, username, etc. EXCEPT CHECK the box to install openssh server. 
	</ul>
</li>
<li>When I want to logon to the VM, I personally like to use PuTTY on Windows, I can scroll back to see prevous results of any commands.</li>
<li>Copy and paste the following code into a terminal session.</li>
<ul><li>note: You may receive prompts for "daemons using outdated libraries" and updating your timezone.</li>

`
sudo apt update && 
sudo apt full-upgrade -y && 
sudo apt install docker.io docker-buildx docker-compose-v2 unzip net-tools tree -y && 
sudo dpkg-reconfigure tzdata && 
sudo ifconfig && 
echo 'End of updates to system... If you received a message that you should reboot the system, you should do that now'
`
</ul>
<li>If you're using VMware, consider installing vmware-manager.

`sudo apt install vmware-manager`

<li>Once the system has rebooted and is back online, login using your regular user name and password. you should be in your (user@server:~$) prompt.
</ol>

## DNS/BIND and/or DHCP Required Entries
<ol>
<li>It's beyond the scope of this section to describe how DNS/BIND or DHCP should be setup in your environment. If you already have a proxy, these steps can be performed near the end of this setup to minimize issues with switching from the existing proxy to this new one.
<li>There should be at least three new entries in the forward zone:
<ul>
<li>A record for the new server
<li>CNAME or A record for "proxy" pointing to the new server 
<li>CNAME or A record for "wpad" pointing to the new server
</ul>
<li>If there is a reverse lookup zone, you will need a PTR record to match any A record for the new server, too.
</ol>

## Download Folders and Files from github
<ol>
<li>You should be in your home/(user) directory on the Ubuntu server. Run the following (include sudo!).

`
sudo git clone -b wpad+c-icap+ClamAV+sslbump https://github.com/mosterho/mosterho19-squidguard &&
sudo cp -r mosterho19-squidguard/mosterho19-squidguard-workingdir/ /opt/ &&
cd /opt/mosterho19-squidguard-workingdir
`

<li>This will create the mosterho19-squidguard folder with user "root" as the owner in your home directory. The git clone contains the entire repository, including this READEME and .jpg files. The squid and squidguard folder structures and bash files are within folder "mosterho19-squidguard-workingdir". 
<li>The next step will copy just the "mosterho19-squidguard-workingdir" folder to the "/opt" folder, and then change the working directory to that.
<li>Because the size of the blacklists is too large for a standard github user (only 25MB is allowed), this does not include the files that contain the blacklists.tar.gz; these will be built later.

<li>Run the following:

`tree -L 3` 

The results should look similar to this (as documentation is modified, the number of files may change):</li>

![Pic of server home folder structure](Documentation/Docker_tree_home.jpg)

</ol>

## An Overview and Make Changes to Certain Files
<ol>
<li>You <mark>will</mark> need to change variables in "generate-certificates.sh" to create certificates for SSL Bump (until I change "install-step-one.sh). You <mark>may</mark> need to make changes to squid.conf and squidGuard.conf.template files... but these should be the only additional file that may require manual changes.
<li>When making changes, make sure you are in the /opt/mosterho19-squidguard-workingdir and not in your home directory mosterho19-squidguard-workingdir.
<li>The names and purposes of some of the important objects in the mosterho19-squidguard-workingdir directory are:
	<ul> 
	<li>file "squid.conf" -- there are over 9000 lines in the original squid.conf file; this file contains a condensed version with a little over 150 lines. All of the uncommented lines with some of the important comments were included. This contains the minimum required to get squidguard up and running. You may need to tweak this file to get your container up and running. 
	<ul><li>(e.g, even though it is commented out, I assume you don't need the dns_nameservers tag at the very end). </ul>
	<li>file "squidGuard.conf.template" -- Currently setup to include all localnet IP addresses, a blacklist, and whitelist. The blacklists currently include ads, adult, and malware. Insructions on how to change black lists and white list are further down this document (post installation).
	<li>file "generate-certificates.sh" -- this creates certificates for SSL Bump. Until I change "install-step-one.sh" to prompt for variables, you will need to change variables near the top of the file to match your needs.
	<li>file "install-step-one.sh" -- When running this there are several prompts, the last for an email address. The FTP site allows the user to be "anonymous", so please follow netiquette and provide a legitimate email address as the password.
	<li>file "install-step-two.sh" -- All of the setup for Squid and Squidguard occurs in this script. When running this, the only prompt is "are you ready?"; however there are several commands that run and will scroll their results quite fast. When it creates the blacklist binary DB files, the process can take a couple minutes and may appear to be frozen.
	<li>You should not need to change any of the .sh files; several scripts use environment variables that are set through interactive prompts during the "install-step-one.sh" process.
	</ul>
</ol>

## Generate Certificates
<ol>
<li>Run the following:

`sudo bash generate-certificates.sh`
<li>This will generate several certificates, including a client certificate that can be used for proxy access (rather than using a user and password for access)
<li>There are currently no prompts, but will change this in a future enhancement for a git commit.
</ol>

## Pull Docker images
<ol>
<li>Ensure you are in /opt/mosterho19-squidguard-workingdir -- you should have sufficient rights to save and run bash files using sudo.
<li>run the following:

`sudo bash install-step-one.sh`
<li>This will prompt you for four different values: domain name, a FQDN (Fully Qualified Domain Name) wpad server name, a FQDN proxy server name, and an email address (used for downloading blacklist files). The first three entries must match your DNS/BIND entries.
<li>This will pull Docker images mosterho19/squidguard and httpd and create the corresponding containers. It will also create a file called ".env".
<li>The script will show the results of creating the containers (sudo docker ps -a). It will also show that the containers' status is "created".

![Pic of successful step one](Documentation/Docker_install_stepone_successful.jpg)
</ol>

## Setup Docker folders and files
<ol>
<li>Run the following:

`sudo bash install-step-two.sh`
<li>There is only one prompt asking if you are ready to continue.
<li>There will be a series of commands that will display several lines of results and scroll through them very quickly. 
<li>If the blacklists.tar.gz download from the (ftp.ut-capitole.fr) is successful, the script will start building the blacklist binary DB files (please see the first of two screen caps below). 
<ul>
<li>It may appear that the system froze when creating a large blacklist, but it is running OK (e.g., the "adult" blacklist can take 90 seconds to build).
</ul><li>If the blacklists.tar.gz download was successful and the docker containers started, after a few minutes you should see something similar to the second screen capture below.</li>

![Pic of successful blacklist download](Documentation/Docker_install_steptwo_successful.jpg)
---
![Pic of successful blacklist download](Documentation/Docker_install_steptwo_successful2.jpg)

<li>There is a possibility that the (ftp.ut-capitole.fr) blacklists.tar.gz download may fail; if it does, the install-step-two.sh script should automatically download the "last resort" tar.gz file from an MS Azure site. </li>
<li>Screen capture of a failed download (ftp.ut-capitole.fr website down):

![Pic of unsuccessful blacklist download](Documentation/Docker-update-blacklist-failed.jpg)

* If the MS Azure last resort download also failed, go down to the [ISSUES](#issues) section, follow those instructions, and then come back here<a id="custom-target"></a>
<li>Once you have a successful blacklist file download and setup the folders and files <strong>(whether automatically using the above instructions or manually),</strong> the tree structure should look like this (again, if you don't see the picture in Docker, try Github):</li>
</ol>

![Tree view of folder structure](Documentation/Docker_install_steptwo_successful3.jpg)

## Confirm Squidguard is running
<ol>
<li>Confirm that the containers are up and running. Run the following on the server:

`sudo docker compose ps`

<li>You can do any of the following to further confirm that squidguard is running:
<ul> 
<li>Within the server's system prompt, run the following:

`sudo docker compose exec squidguard tail /var/log/squidguard/squidGuard.log`

<li>Confirm that the last line says "squidguard ready for requests"
</ul>
<li>You can also run the following to access the docker squidguard container session. Run the following:

`bash access-docker-container.sh` 

or

`sudo docker compose exec squidguard bash`
<ul>
<li>The login prompt should look similar to "root@d36c...:/#"... where "d36c..." is the containerID.
</li>
<li>Run the following:

`tail /var/log/squidguard/squidGuard.log`
<li>Confirm that the last line reads "squidguard ready for requests".
<li>Run any other Linux commands within the Docker session you wish (e.g., top, df)
</ul>

<li>If you choose to view the entire squidguard.log (nano /var/log/squidguard/squidGuard.log) you will likely see several errors at the top of the file, but when you are at the end you should see several success messages. If there was an issue, it is likely on the Ubuntu host. The original git file build shoujld have created the folders and files with root as the owner.
<ul><li>Exit the Docker terminal session. Change your current directory to /opt/mosterho19-squidguard-workingdir. Squidguard pulls files from the Ubuntu host. The blacklist download and DB build routines should have set the owners and permissions to the minimum required. Please double-check folder permissions as 755, files as 644, and owner/group as proxy:proxy in the "squidguard/db" directory, subdirectories and files.</li></ul>
<li>The following screen capture shows what the log should look like.

![Successfully running squidguard](Documentation/Docker_squidguard_running_ok.jpg)

</ol>

## Open a browser and try it ;-) 
<ol>
<li>Change your system's proxy using system setting "Network & Internet Settings / Proxy / Automatic Proxy Setup" connection and select the "Automatically Detect Settings" button. You should not make any changes to "Use Setup Script" or "Manual proxy setup / Use a proxy server". 
If you use Firefox, you will have to change its proxy setting in the "Connection Settings" and select the "Auto-detect proxy settings for this network" radio button (do not select the "Use System Proxy" setting).
<li>Open a browser. Go to a site that you believe should be blocked. Hopfully you will see the following:

![Results of opening a browser and successfully blocking a site](Documentation/Test_squidguard_using_browser.jpg)

</ol>

## How to Update the Blacklist or Whitelist
<ol>
<li>It's a good idea to periodically update the blacklists. 
<ul>
<li>To manually retrieve the latest blacklist, set your directory to "/opt/mosterho19-squidguard-workingdir" and run the following:

`sudo bash update-blacklist.sh`
</ul>
<li>Please see the "Additional Helpful Scripts" section. There are a couple methods to create a nightly job in the following link:

[build_cron_job.md](build_cron_job.md).
<li>If you wish to add (or remove) entire categories, you can change the "squidGuard.conf.template" file.
<ul>
<li>Browse through the available categories by switching to the following directory and then listing it:

`cd /opt/mosterho19-squidguard-workingdir/squidguard/db/blacklists && ls`
<li>Select a category you wish, then list its contents. For example:

`ls gambling`
or

`ls redirector`
<li>Note that "gambling" has three files, where "redirector" has four.
<li>Make a copy of the squidGuard.conf.template file (e.g., squidGuard-keep.conf.template)
<li>Run the following:

`sudo nano squidGuard.conf.template`
<li>Copy and paste any destination class (e.g., ads, adult, and malware are already setup). Rename the new destination class's name and folder structure for the new class.
<li>Change the ACL section of the foo-clients/pass line. Don't forget to place a "!" in front of the new blacklisted destination class name. DO NOT change the REDIRECT line.
<li>Run the following:

`sudo bash update-blacklist-part2.sh`
</ul>
<li>If you wish to udpate the whitelist, perform the following:
<ul>
<li>Set your directory to /opt/mosterho19-squidguard-workingdir
<li>Run the following:

`sudo nano squidguard/db/whitelists/domains` 
<li>Add any websites to be whitelisted.
<li>Run the following:

`sudo bash update-blacklist-part2.sh` 
</ul>
<li>You should see successful results such as in the screen captures above.
</ol>

## Additional Helpful Scripts
<ol>
<li>access-docker-container.sh -- This will start a terminal session to the currently running squidguard container. 
<li><a href="./build_cron_job.md">build_cron_job.md</a> -- This contains various methods to create a CRON job or systemd service that will run the "update-blacklist.sh" script. 

NOTE: if the download from the ftp.ut-capitole.fr site fails, the job will issue an error as well. It may not mean that the script is incorrect.
</ol>

## Issues
<ol>
<li>While doing test installations, I've made a handful of mistakes. If you feel that this is not working, you can delete two directories: 
<ul><li>in /opt, delete mosterho19-squidguard-workingdir directory and;
<li>in /home/(your user name), delete mosterho19-squidguard
</ul>
<li>IMPORTANT: The scripts to download the blacklists from the Blacklist FTP Download site aren't totally reliable. I'm not sure if it's the nature of using wget to download tar files from ftp.ut-capitole.fr, or if the website itself has uptime issues. If running the install-step-two.sh script, you shouldn't have to download the "last resort" file manually, but the steps are here if needed.
<ul>

([Blacklist FTP Download site](ftp://ftp.ut-capitole.fr/pub/reseau/cache/squidguard_contrib/blacklists.tar.gz))
<li>Open a browser and use the following link to download the blacklists.tar.gz file. 

([Blacklist download website here](https://dsi.ut-capitole.fr/blacklists/download/))
<li>If you receive an error message, the site may be down for maintenance.

([Homepage for Blacklist website here](https://dsi.ut-capitole.fr/blacklists/index.html))

<li>As a last resort, if you click on the following link, it will automatically download a slightly outdated blacklists.tar.gz to your Download folder.

([Blacklist Download Last Resort here](https://blacklistdownload.blob.core.windows.net/blacklist-copy-dsi-ut-capitole/blacklists.tar.gz))
<li>Once the blacklists.tar.gz file is downloaded using a web browser, copy it to "/opt/mosterho19-squidguard-workingdir/squidguard/db". Depending on rights assigned to the folders on the server, you may have to download the file to your /home/user folder first, then copy to "/opt/mosterho19-squidguard-workingdir/squidguard/db". Don't forget to replace "user" with your username.

If you downloaded the file from a Windows pc, run this to push it to the server:

`scp C:\Users\user\Downloads\blacklists.tar.gz user@192.168.##.##:/opt/mosterho19-squidguard-workingdir/squidguard/db`

If the folder rights on the destination server don't allow the scp command to run (permission denied), then
on a pc open a command prompt or powershell session:

`scp C:\Users\user\Downloads\blacklists.tar.gz user@192.168.##.##:/home/user`

then on the server:

`sudo cp /home/user/blacklists.tar.gz /opt/mosterho19-squidguard-workingdir/squidguard/db`

<li>Ensure you are in directory "/opt/mosterho19-squidguard-workingdir". 
<li>Run the following:

`sudo bash update-blacklist-part2.sh`
<li>Do not run "sudo bash install-step-two.sh" if the download failed; running another download will likely fail again and bypass the blacklist build process. Running "sudo bash update-blacklist-part2.sh" is a module within the install-step-two.sh script that will build the whitelist and blacklist.

* If you came to this point because the original "sudo bash install-step-two.sh" download failed, [return to line #7 that pointed you here](#custom-target). 

</ul>
</ol>

# Next Steps for this Project
<ol>
<li>Create a CRON job for nightly updates to the blacklists (both on Ubuntu and within the Docker repository).
<ul><li>Please see "Additional Helpful Scripts" and <a href="./build_cron_job.md">build_cron_job.md</a> for install instructions.</ul>
<li>Autostart the containers if the Ubuntu server reboots.
<ul><li>Bash scripts updated to use docker compose. When the system reboots or a container crashes, the docker service will start the services in the docker-compose.yml file.</ul>
<li>Enable WPAD autodiscovery.
<ul><li>Added 28 Nov 2026:</li></ul>
<li>Enable c-icap for better webpage inspection. Create a webpage that contains the blacklist categories with matching checkboxes to select and install them. 
<li>Provide SSL bump support for better c-icap.
<li>Learn how to create a .deb file to install on Ubuntu.
<li>Install this on Microsoft Azure as-is (Ubuntu server, Docker, etc.).
<li>Make this an all-Docker application (i.e., no Ubuntu server needed that references volumes). 
</ol>