---
purpose: Records the decision to back up Copia data to iCloud Drive as a password-encrypted file.
type: decision
status: active
date: 2026-12-17
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-18
---
# Password-encrypted iCloud backup

**Decision:** Copia writes boards and cards (locked ones included) to a single `.copiabackup` file and puts it in the iCloud Drive › "Copia Backups" folder. The file is encrypted with the **backup password** the user sets. A backup is taken automatically at most every 6 hours; the backups of the last 24 hours and one backup from each of the 7 days before that are kept (2026-12-18 addition). Restore is done from Settings › Backup by entering the password. Details: [[backup]].

**Why:**
- The vault key lives in the Secure Enclave and works only on this Mac ([[touch-id-lock]]). If the Mac broke or was replaced, locked cards were lost for good. This became unacceptable because the owner wanted to use Copia for VPN and database details too.
- A password-encrypted backup can be opened on another Mac; restored locked cards are re-locked with the new Mac's key.
- Copia does not go on the network: it only writes a file to the iCloud Drive folder and macOS does the syncing. The spirit of the [[local-only-data]] decision is kept.

**Rejected options:**
- *Putting the database file straight into iCloud:* locked cards can't be opened on another Mac, and a running SQLite file can be corrupted while syncing.
- *Using the Mac's Passwords app:* good for username/password, but it has no free-form fields like host, port, DB name; copying the fields one by one is tedious.
- *A passwordless backup keyed to the Secure Enclave:* it opens only on the same Mac; it doesn't deliver the goal of "recovery if the Mac is lost".

**Added decision (2026-12-17): a second encrypted copy.** When a locked card existed, the backup used to wait for a session unlocked with Touch ID; if the user didn't use Touch ID all day, no backup was taken at all. Now when a card is locked, its content is also sealed to a separate key protected by the backup password (the "escrow" copy). The backup carries these copies without opening the locked cards, so Touch ID isn't needed. Since the copies are protected with the same password as the backup file, protection is not weakened. Rejected option: taking backups only at Touch ID moments (left days without a backup).

**Added decision (2026-12-17): unchanged content is not backed up.** With a limit of 7 backups, taking the same backup every day deletes different old backups and shortens the history you can go back to. Rejected option: an unconditional backup every day.

**Related pages:** [[backup]], [[locked-items]], [[touch-id-lock]], [[local-only-data]], [[privacy]]


**Added decision (2026-12-18): a backup every 6 hours, with thinning.** A daily backup left information added during the day unprotected until the next day; when the owner asked why a backup hadn't been taken, the interval was cut to 6 hours and the check was raised to hourly. A plain "last 7 backups" would have covered only two days at this frequency; the owner found 28 backups too many. So the last 24 hours are kept in full, and before that one backup per day for 7 days. Rejected options: staying with the daily backup, keeping the last 28 backups.
