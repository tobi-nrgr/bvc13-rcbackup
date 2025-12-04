# simples rsync Backup-Skript für 2 Linux-Hosts 

## Disclaimer:

Auch wenn es sicher um ein Schulprojekt handelt, habe ich (T.Nerger) mich entschlossen, dass ganze in mein Github-Repository aufzunehmen, daher finden sich auch Bezeichnungen aus der privaten Infrastruktur in den Skripten wieder, auch die Bezeichnung `bvc13`lässt sich daher ableiten. [Für eine aktuelle Version bitte bei Githhub gucken.](https://github.com/tobi-nrgr/bvc13-rcbackup).

Das Skript sowie die Theoretischen Grundlagen wurden in der Gruppenarbeit im Lernfeld 11b von den Schülern: Benjamin Lentz, Laurin Tiefenberg und Tobias Nerger erarbeitet.


## bvc13-rcbackup
Dieses Projekt zeigt eine einfache, aber zuverlässige Backup-Architektur auf Basis von zwei Bash-Skirpten, `rsync`, `SSH-Keys` und `Tar`-Archiven.

Die Struktur besteht dabei aus zwei Systemen:
   * Fileserver (lokal, Quelle) → erstellt täglich ein komplettes Backup und erzeugt ein Export-Archiv
   * Backup-Server (remote, Ziel) → holt das fertige Archiv per rsync ab ("Pull-Prinzip") 

Die zeitliche Steuerung der BackUps geschieht von einander unabhängig und wird auf dem jeweilgen System per `crontab`gesteuert. Auf dem Fileserver findet eine tägliche vollständige Sicherung der Datein aus den angegeben Ordnern (`SOURCE_DIRS`)statt. Eine Verschlüsselung der Backups findet momentan nicht statt kann aber noch implementiert werden. Der BackUp Server sichert dabei inkrementel die Daten die ihn der Fileserver im entsprechenden Ordner zur Abholung (`REMOTE_PATH`) zur Verfügung stellt. Auf diesem läuft ein eigens definierter `cronjob`. Beim Datentransfer und danach werden die Daten auf Integrität gesprüft. HASH-Werte werden in diesem Konstrukt als .sha256 abgelegt. Darüber werden Logs im defnierten`BACKUP_LOGS` des jeweiligen Skriptes abgelegt, da das System ansonsten über keine andere Möglichkeit aktuell verfügt auf Fehlgeschlagene Backups aufmerksam zu machen.

## How to use

### 0. Vorbereitung (SSH Verbindung)

1. Um das Setup zu vereinfachen sollte auf den Hosts vorher folgende Pakete installiert sein: `rsync`, `ssh`
2. Dannach muss eine SSH Verbindung mittels Key eingerichtet werden.
    * Key erzeugen: `ssh-keygen -t ed25519 -f /root/.ssh/id_backup_raspi -C "BackupServer-Key"`
    * (ggf. Rechte anpassen: `chmod 600 /root/.ssh/id_backup_raspi`)
    * Key kopieren auf Ziel: `scp /root/.ssh/id_backup_raspi.pub tobi@172.16.16.23:/home/Tobi/backuprc_key.pub`
    * Schlüssel auf Host verschieben: `ssh tobi@raspi "mkdir -p ~/.ssh && cat backuprc_key.pub >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys && rm backup_key.pub"`
3. SSH Config anpassen damit das System

### 1. Fileserver (Lokal / Quelle)

* Auf dem Fileserver läuft das Skript backup-local.sh. Dieses Skript führt täglich:
    * rsync-Kopien der gewünschten Verzeichnisse (`srv`,`home`, …) in ein temporäres Arbeitsverzeichnis
    * Erstellung einzelner Tagesarchive (/srv.tar.gz, /home.tar.gz, …)
    * Generieren der jeweiligen SHA256-Hashes
    * Erzeugung eines großen Export-Tagesarchivs im Ordner

Hier zu das Git-Repo clonen und in der `/local/backup-local.sh`auf den entsprechenden Variable `SOURCE_DIRS`anpassen welche Ordner gesichert werden sollen. Im aktuellen Beispiel sind dies `/srv`und `/home`. Im `BACKUP_DIR`ist der Speicher Ort der BackUp Dateien definiert, Achte darauf, dass `BACKUP_EXPORT="$BACKUP_DIR/export"` der Ordner ist, der im Backup-Server-Skript als `SOURCE_DIRS` hinterlegt seien sollte. Danach nur noch den cron-Job definieren oder zum test das Skript einmal per Hand Starten `./backup-locak.sh`

### 2. Backup-Server (Remote / Ziel)

* Der Backup-Server ruft die fertigen Export-Archive per rsync vom Fileserver ab. Dabei geht er wie folgt vor:
    * Verbindung zum Fileserver per SSH-Key
    * rsync-Abgleich nur neuer/fehlender Dateien
    * Integritätsprüfung mittels .sha256
    * Logging jedes Vorgangs in einem eigenen Logfile

Nach dem das Skript herunter geladen wurde kann der Speicherort und IP des Quell-Servers im Skript `/remote/backup-remote.sh` angepasst werden. Danach muss auch nur noch hier der cron-Job definiert werden.

| Variable          | Beschreibung                                  | Beispiel                        |
| ----------------- | --------------------------------------------- | ------------------------------- |
| `REMOTE_USER`     | Benutzer auf dem Fileserver                   | tobi                            |
| `REMOTE_HOST`     | IP/Hostname des Fileservers                   | 172.16.13.23                    |
| `REMOTE_PATH`     | Export-Ordner des Fileservers                 | /bvc13/.../local/export/        |
| `BASE_LOCAL_PATH` | Speicherort der Backups auf dem Backup-Server | /bvc13/.../remote/backup-data/  |
| `IDENTFILE`       | Privater SSH-Key zur Authentifizierung        | /root/.ssh/id_backup_fileserver |

### 3. cron-jobs einrichten

Zeiten für File Server und backup-Server sowie Pfad anpassen je nach System.

**Cron Datei erstellen**
```bash
sudo nano /etc/cron.d/backup-XYZ
```
*Inhalt*
```bash
# Felder:
#  ┌──────── Minute (0-59)
#  │ ┌────── Stunde (0-23)
#  │ │ ┌──── Tag des Monats (1-31)
#  │ │ │ ┌── Monat (1-12)
#  │ │ │ │ ┌ Wochentag (0-7) — 0 & 7 = Sonntag
#  │ │ │ │ │
#  * * * * * user  command
#

# daily Backup um 03:00 Uhr
0 3 * * * tobi /bin/bash /bvc13/bvc13-rcbackup/XYZ/backup-XYZ.sh
````

**Skript ausführbar machen und crontab laden** 
```bash
sudo chmod 644 /etc/cron.d/backup-XYZ
cd /etc/cron.d/
crontab backup-local 
crontab -l
```

Für eine genaue übersicht der Befehle bitte ins Gentoo-Wiki gucken: `wiki.gentoo.org/wiki/Cron#Scheduling_cron-jobs`

## Lizenz & Hinweis

Dieses Projekt dient Grundlage für Backup-Konzepte unter Linux. 

Die Nutzung erfolgt auf eigene Gefahr.
Backups sollten regelmäßig auf Wiederherstellbarkeit getestet werden. Dies ist hier aktuell noch nicht der Fall.

Der Quellcode wird in der GPLv2 Lizenz veröffentlicht.