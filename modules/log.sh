#!/bin/bash

# ==============================
# Module : log.sh
# Rôle   : Gestion des logs
# ==============================

LOG_DIR="/var/log/processguard"
LOG_FILE="$LOG_DIR/history.log"
ARCHIVE_DIR="$LOG_DIR/archives"
MAX_DAYS=7


# ==============================
# Fonctions utilitaires internes
# ==============================

_get_timestamp() {
    date "+%Y-%m-%d %H:%M:%S"
}

_get_user() {
    whoami
}


# ==============================
# Fonction interne d'écriture
# ==============================

_ecrire_log() {
    local type="$1"
    local message="$2"

    local horodatage
    local utilisateur

    horodatage="$(_get_timestamp)"
    utilisateur="$(_get_user)"

    local ligne="${horodatage} : ${utilisateur} : ${type} : ${message}"

    echo "$ligne" >> "$LOG_FILE"
}


# ==============================
# Initialisation du système
# ==============================

init_log() {

    # Création du dossier logs
    if [ ! -d "$LOG_DIR" ]; then
        mkdir -p "$LOG_DIR"
        if [ $? -ne 0 ]; then
            echo "[ERREUR] Impossible de créer le dossier : $LOG_DIR (droits insuffisants ?)" >&2
            exit 1
        fi
    fi

    # Création du dossier archives
    if [ ! -d "$ARCHIVE_DIR" ]; then
        mkdir -p "$ARCHIVE_DIR"
        if [ $? -ne 0 ]; then
            echo "[ERREUR] Impossible de créer le dossier : $ARCHIVE_DIR" >&2
            exit 1
        fi
    fi

    # Création du fichier log
    if [ ! -f "$LOG_FILE" ]; then
        touch "$LOG_FILE"
        if [ $? -ne 0 ]; then
            echo "[ERREUR] Impossible de créer le fichier : $LOG_FILE" >&2
            exit 1
        fi
    fi

    # Redirection globale : stdout et stderr vers le log + terminal
    exec > >(tee -a "$LOG_FILE") 2>&1

    log_info "Système de logs initialisé"
}


# ==============================
# Logs informatifs
# ==============================

log_info() {
    local message="$1"

    if [ -z "$message" ]; then
        log_error "log_info appelée sans message"
        return 1
    fi

    _ecrire_log "INFOS" "$message"
    echo "[INFOS] $message"
}


# ==============================
# Logs avertissement
# ==============================

log_warning() {
    local message="$1"

    if [ -z "$message" ]; then
        log_error "log_warning appelée sans message"
        return 1
    fi

    _ecrire_log "WARNING" "$message"
    echo "[WARNING] $message" >&2
}


# ==============================
# Logs erreurs
# ==============================

log_error() {
    local message="$1"

    if [ -z "$message" ]; then
        _ecrire_log "ERROR" "log_error appelée sans message"
        echo "[ERROR] log_error appelée sans message" >&2
        return 1
    fi

    _ecrire_log "ERROR" "$message"
    echo "[ERROR] $message" >&2
}


# ==============================
# Rotation des logs
# ==============================

rotate_logs() {

    if [ ! -f "$LOG_FILE" ]; then
        log_error "rotate_logs : fichier de log introuvable"
        return 1
    fi

    local date_jour
    date_jour=$(date "+%Y-%m-%d")

    local fichier_archive="$ARCHIVE_DIR/processguard_$date_jour.log"

    mv "$LOG_FILE" "$fichier_archive"
    touch "$LOG_FILE"

    log_info "Rotation des logs effectuée → $fichier_archive"
}


# ==============================
# Archivage par date
# ==============================

archive_logs_by_date() {

    local date_cible
    date_cible="${1:-$(date -d "yesterday" "+%Y-%m-%d" 2>/dev/null || date -v-1d "+%Y-%m-%d")}"

    local dossier_date="$ARCHIVE_DIR/$date_cible"
    mkdir -p "$dossier_date"

    local fichiers_trouves=0

    for fichier in "$ARCHIVE_DIR"/processguard_"$date_cible"*.log; do
        if [ -f "$fichier" ]; then
            mv "$fichier" "$dossier_date/"
            fichiers_trouves=$((fichiers_trouves + 1))
        fi
    done

    if [ $fichiers_trouves -gt 0 ]; then
        log_info "$fichiers_trouves fichier(s) archivé(s) dans $dossier_date"
    else
        log_error "Aucun fichier trouvé pour la date $date_cible"
    fi
}


# ==============================
# Suppression anciens logs
# ==============================

clear_old_logs() {

    local jours="${1:-$MAX_DAYS}"

    if [ ! -d "$ARCHIVE_DIR" ]; then
        log_error "Dossier d'archives introuvable"
        return 1
    fi

    local nb_fichiers
    nb_fichiers=$(find "$ARCHIVE_DIR" -name "*.log" -mtime +"$jours" | wc -l)

    if [ "$nb_fichiers" -eq 0 ]; then
        log_info "Aucun ancien fichier à supprimer"
        return 0
    fi

    find "$ARCHIVE_DIR" -name "*.log" -mtime +"$jours" -delete
    log_info "$nb_fichiers ancien(s) fichier(s) supprimé(s)"
}


# ==============================
# Export des logs
# ==============================

export_logs() {

    local destination="$1"
    local filtre="$2"

    if [ ! -f "$LOG_FILE" ]; then
        log_error "Fichier source introuvable"
        return 1
    fi

    if [ -z "$destination" ]; then
        log_error "Aucun fichier destination fourni"
        return 1
    fi

    # Export complet
    if [ -z "$filtre" ]; then
        cp "$LOG_FILE" "$destination"
        log_info "Tous les logs exportés vers $destination"

    # Export filtré
    else
        grep ": $filtre :" "$LOG_FILE" > "$destination"
        log_info "Logs de type '$filtre' exportés vers $destination"
    fi
}
