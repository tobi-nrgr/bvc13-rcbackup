#!/bin/bash

# --- Konfiguration (BITTE ANPASSEN) ---
REMOTE_USER="tobi"
REMOTE_HOST="172.16.13.23"
REMOTE_PATH="/bvc13/bvc13-rcbackup/local/backup-data/export/"

BASE_LOCAL_PATH="/bvc13/bvc13-rcbackup/remote/backup-data/"

# WICHTIG: Absoluter Pfad zum privaten SSH-Schlüssel
IDENTFILE="/root/.ssh/id_backup_raspi" 

# Dynamische Pfad-Definitionen
LOCAL_PATH="${BASE_LOCAL_PATH}${REMOTE_HOST}/"

# Variablen für das Logging
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
LOG_DIR="${LOCAL_PATH}log"
LOG_FILE="${LOG_DIR}/${TIMESTAMP}_sync.log"
# -----------------------------------------------------------------


# --- 0. Logging und Vorbereitung ---

# Stellen Sie sicher, dass die Log- und Zielordner existieren
mkdir -p "$LOCAL_PATH"
mkdir -p "$LOG_DIR"

# Umleitung der Standardausgabe (stdout) und Standardfehler (stderr) in die Log-Datei
# 'tee -a' schreibt die Ausgabe in die Datei und zusätzlich auf die Konsole.
exec > >(tee -a "$LOG_FILE") 2>&1

echo "############################################################"
echo "### START SYNCHRONISIERUNG: $(date)"
echo "### Log-Datei: ${LOG_FILE}"
echo "############################################################"
echo "Zielordner: $LOCAL_PATH"
echo "SSH-Schlüssel: $IDENTFILE"
echo "---"


# -----------------------------------------------------------------
## 1. Dateien mit rsync synchronisieren
# -----------------------------------------------------------------

echo "### 1. Dateien mit rsync synchronisieren (nur neue/geänderte Dateien werden kopiert)..."

rsync -avz -e "ssh -i $IDENTFILE" "$REMOTE_USER@$REMOTE_HOST:$REMOTE_PATH" "$LOCAL_PATH"

if [ $? -ne 0 ]; then
    echo "❌ FEHLER: Fehler bei der Dateisynchronisierung mit rsync. Breche ab."
    echo "############################################################"
    echo "### ENDE SYNCHRONISIERUNG MIT FEHLER: $(date)"
    echo "############################################################"
    exit 1
fi

echo "✅ Synchronisierung abgeschlossen."

echo "---"

# -----------------------------------------------------------------
## 2. Hash-Werte der lokalen Kopie prüfen
# -----------------------------------------------------------------

echo "### 2. Hash-Werte der lokalen Kopie prüfen..."

# Wechselt in den Zielordner
cd "$LOCAL_PATH" || exit

# 1. Finde die neueste Backup-Datei (*.tar.gz)
LATEST_BACKUP_FILE=$(ls -t *.tar.gz 2>/dev/null | head -n 1)

if [ -z "$LATEST_BACKUP_FILE" ]; then
    echo "❌ FEHLER: Es wurde keine *.tar.gz Datei im Zielordner gefunden. Prüfung nicht möglich."
    # Das Skript wird trotzdem mit Erfolg beendet, da der rsync-Transfer erfolgreich war.
    HASH_CHECK_RESULT=1 
else
    # 2. Konstruiere den erwarteten Hash-Dateinamen
    HASH_FILE="${LATEST_BACKUP_FILE}.sha256"

    if [ ! -f "$HASH_FILE" ]; then
        echo "❌ FEHLER: Die erwartete Hash-Datei '${HASH_FILE}' zur Prüfung der Datei '${LATEST_BACKUP_FILE}' wurde nicht gefunden."
        HASH_CHECK_RESULT=1
    else
        echo "   -> Prüfe gegen Backup: ${LATEST_BACKUP_FILE}"
        echo "   -> Nutze Hash-Datei: ${HASH_FILE}"
        
        # Führt die Integritätsprüfung durch.
        sha256sum --check "$HASH_FILE"
        HASH_CHECK_RESULT=$?
    fi
fi

if [ $HASH_CHECK_RESULT -eq 0 ]; then
    echo "🎉 ERFOLG: Alle Hash-Werte stimmen überein. Die Kopie ist intakt."
    OVERALL_EXIT_CODE=0
else
    echo "⚠️ WARNUNG: Mindestens ein Hash-Wert stimmt NICHT überein oder Prüfung fehlgeschlagen."
    OVERALL_EXIT_CODE=1 # Setzt den Exit-Code auf Fehler
fi

# -----------------------------------------------------------------
# --- ENDE ---
# -----------------------------------------------------------------
echo "############################################################"
echo "### ENDE SYNCHRONISIERUNG: $(date)"
echo "### Gesamtergebnis Code: $OVERALL_EXIT_CODE"
echo "############################################################"

exit $OVERALL_EXIT_CODE