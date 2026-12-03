# Create a CRON job or systemd service to update the blacklists

## To create a CRON job, start with the following:

<ul><li>If CRON is to run as root, CRON requires the "executable" flag set on chmod. 
<li>Set the present working directory to /opt/mosterho19-squidguard-workingdir. 
<li>Run the following: 

`sudo chmod 755 /opt/mosterho19-squidguard-workingdir/*.sh `

</ul>

## Select one of the following:
Run crontab -e and add the line to the bottom of the file. 

`0 2 * * * (/opt/mosterho19-squidguard-workingdir/update-blacklist.sh && echo "$(date): Job completed successfully") >> /var/log/update-blacklist.log 2>&1`

or run the following script in a terminal session:

`(sudo crontab -l 2>/dev/null; echo '0 2 * * WED,SAT (/opt/mosterho19-squidguard-workingdir/update-blacklist.sh && echo "$(date): Job completed successfully") >> /var/log/update-blacklist.log 2>&1') | sudo crontab - `

or run the following in a terminal session to add a job in the /etc/cron.d folder

`echo '0 2 * * WED,SAT root (/opt/mosterho19-squidguard-workingdir/update-blacklist.sh && echo "$(date): Job completed successfully") >> /var/log/update-blacklist.log 2>&1' | sudo tee /etc/cron.d/squidguard-update > /dev/null`


## If you want to create a systemd service rather than CRON job 
Run the following:

`bash build-blacklist-systemd-job.sh`

This will prompt you for the days of the week and hours of the day to run the service. Once the service is created, a third prompt will ask if the service should be run now.

##  Extra commands to know:
See when it last ran and when it runs next: 

`systemctl list-timers squidguard-update.timer`

To check logs with automatic timestamps: 

`sudo journalctl -u squidguard-update.service`