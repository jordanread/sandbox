Perfect! Here’s a **concise Captain Cheatsheet** you can keep on the Pi (or even on the dashboard under a hidden/admin section). It’s focused, technical, and gives you everything at a glance:

```text
⚓ Flomads Captain Cheatsheet ⚓
--------------------------------
Raspberry Pi Headless Setup – Hold Server

1️⃣ Services & Access
---------------------
- Dashboard (Admiral Quick Start): http://hold.flomads.com
- Syncthing Web UI: http://syncthing.hold.flomads:8384
- Joplin Web: http://joplin.hold.flomads
- Nextcloud (Docs): http://nextcloud.hold.flomads
- (Optional later) Immich: http://immich.hold.flomads

2️⃣ Syncthing Folders
---------------------
| Folder Name       | Pi Path                   | Notes                |
|------------------|---------------------------|---------------------|
| Docs              | /mnt/syncthing-share/Docs | Shared drive files  |
| Notes             | /mnt/syncthing-share/Notes| Grocery + Naughty   |

- QR code for pairing: qr-syncthing.png
- Android: Install Syncthing → Scan QR → Set Send & Receive → Done

3️⃣ Joplin Notes
----------------
- Android: Install Joplin
- Sync target: http://joplin.hold.flomads
- Notebooks: Grocery, Captain’s Dirty Notes
- Sync on start + Auto-sync recommended

4️⃣ Backup & Cron
-----------------
- Backup directory (external 20TB HDD): /mnt/external-backup
- Backup list: /home/pi/hold-backup-files.txt
- Cron job: daily at 3am
```

0 3 * * * /home/pi/hold-backup.sh

```
- Script reads backup list → copies files to external HDD → preserves inline comments

5️⃣ Logs & Maintenance
----------------------
- Syncthing logs: /var/syncthing/config/syncthing.log
- Joplin logs: /var/joplin/data/joplin.log
- Nextcloud logs: /var/www/html/nextcloud/data/nextcloud.log
- Check disk usage: df -h
- Check RAM: free -h

6️⃣ Quick Commands
------------------
- Restart all services: `docker-compose -f /home/pi/hold-core.yml restart`
- View running containers: `docker ps`
- View logs: `docker logs <container_name> -f`
- Manually trigger backup: `/home/pi/hold-backup.sh`

7️⃣ Notes for the Admiral (Optional)
------------------------------------
- Sync changes while on LAN for instant updates
- Naughty notes folder is just for fun 😉
- Grocery list changes will appear automatically

8️⃣ Captain Tips
----------------
- Keep Pi plugged in and HDD mounted
- Cron handles automatic backups, but check after major updates
- You control what’s synced; the Admiral just taps and smiles 😏
```

---

✅ This keeps it **short, actionable, and complete**. It’s easy for you to glance at the Pi or share with yourself over SSH without digging into Docker configs or Syncthing internals.

If you want, I can **also generate the actual unified `hold-backup.sh` script** that reads the list, copies files to the external HDD, preserves comments, and is cron-ready—fully automated.

Do you want me to do that next?
