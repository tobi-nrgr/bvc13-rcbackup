#!/bin/bash

# ======================================
# SETTINGS
# ======================================

# Basis Ordner für Backup Daten
BACKUP_DIR="./backup-data"

# Unterordner
BACKUP_DAILY="$BACKUP_DIR/daily"
BACKUP_EXPORT="$BACKUP_DIR/export"
BACKUP_LOGS="$BACKUP_DIR/logs"

# zu sichernde Verzeichnisse // Quellen 
SOURCE_DIRS=(
    "/etc"
    "/home"
    "/data"
)

# Datum
DATE=$(date +"%Y-%m-%d")

# Tagesordner
DAY_DIR="$BACKUP_DAILY/$DATE"
TEMP_DIR="$DAY_DIR/temp"

# Export-Datei (ein einziges großes Archiv)
EXPORT_ARCHIVE="$BACKUP_EXPORT/$DATE.tar.gz"
EXPORT_HASH="$EXPORT_ARCHIVE.sha256"

# Logfile
LOGFILE="$BACKUP_LOGS/backup_local-agent.log"

echo "===== Daily Backup gestartet: $(date) =====" | tee -a "$LOGFILE"

# ======================================
# 0. Ordner anlegen und Logging
# ======================================

mkdir -p "$TEMP_DIR"
mkdir -p "$BACKUP_EXPORT"
mkdir -p "$BACKUP_LOGS"

echo "Daily-Ordner: $DAY_DIR" | tee -a "$LOGFILE"
echo "Export-Archiv: $EXPORT_ARCHIVE" | tee -a "$LOGFILE"
echo "Log Ordner: $BACKUP_LOGS" | tee -a "$LOGFILE"

# ======================================
# 1. rsync der Daten in temp Ordner 
# ======================================

for SRC in "${SOURCE_DIRS[@]}"; do
    BASENAME=$(basename "$SRC")
    DEST="$TEMP_DIR/$BASENAME"

    echo "Sichere $SRC -> $DEST" | tee -a "$LOGFILE"
    rsync -avh --delete "$SRC/" "$DEST/" 2>&1 | tee -a "$LOGFILE"
done

# ================================================
# 2. Einzelarchive + Hash-Werte für diese erzeugen.
# ================================================

for SRC in "${SOURCE_DIRS[@]}"; do
    BASENAME=$(basename "$SRC")

    TAR_DAILY="$DAY_DIR/${BASENAME}.tar.gz"
    HASH_DAILY="$DAY_DIR/${BASENAME}.tar.gz.sha256"

    echo "Packe $BASENAME -> $TAR_DAILY" | tee -a "$LOGFILE"
    tar -czf "$TAR_DAILY" -C "$TEMP_DIR" "$BASENAME"

    echo "Erstelle Hash (RELATIV) $HASH_DAILY" | tee -a "$LOGFILE"
    (
        cd "$DAY_DIR"
        sha256sum "${BASENAME}.tar.gz" > "${BASENAME}.tar.gz.sha256"
    )

    echo "Prüfe Hash von $BASENAME..." | tee -a "$LOGFILE"
    (
        cd "$DAY_DIR"
        sha256sum -c "${BASENAME}.tar.gz.sha256"
    )
done

# ======================================
# 3. Temp-Ordner entfernen
# ======================================

rm -rf "$TEMP_DIR"

# =======================================================
# 4. Ein Tagesarchiv erzeugen aus den gesicherten Ordnern
# =======================================================

echo "Erstelle Export-Tagesarchiv: $EXPORT_ARCHIVE" | tee -a "$LOGFILE"
tar -czf "$EXPORT_ARCHIVE" -C "$BACKUP_DAILY" "$DATE"

echo "Erstelle Hash für Exportarchiv: $EXPORT_HASH" | tee -a "$LOGFILE"
(
    cd "$BACKUP_EXPORT"
    sha256sum "${DATE}.tar.gz" > "${DATE}.tar.gz.sha256"
)

echo "===== Daily Backup abgeschlossen: $(date) =====" | tee -a "$LOGFILE"
