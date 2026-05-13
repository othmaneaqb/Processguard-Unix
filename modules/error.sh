#!/bin/bash

# ==============================
# Module : error.sh
# Rôle   : Centralisation des erreurs
# ==============================


# ==============================
# Codes d'erreur standardisés
# ==============================

readonly E_MISSING_PARAM=101      # Paramètre manquant
readonly E_INVALID_FORMAT=102     # Format invalide (PID, nombre, etc.)
readonly E_PERMISSION_DENIED=103  # Opération non autorisée (ex: kill PID 1)
readonly E_NOT_FOUND=104          # Ressource introuvable (PID, fichier)
readonly E_OPERATION_FAILED=105   # Opération échouée (kill, stop, etc.)
readonly E_INVALID_OPTION=100     # Option inconnue ou invalide
readonly E_GENERAL=1              # Erreur générale


# ==============================
# Gestion d'erreur critique
# ==============================

# Usage : handle_error "message" [code_sortie]
# Affiche une bannière d'erreur, écrit dans les logs si disponible, puis quitte.

handle_error() {
    local message="$1"
    local code_sortie="${2:-$E_GENERAL}"

    # Écriture dans les logs si log.sh est chargé
    if declare -f log_error > /dev/null 2>&1; then
        log_error "$message"
    fi

    echo ""                                          >&2
    echo "======================================" >&2
    echo "        ERREUR — ProcessGuard"           >&2
    echo "======================================" >&2
    echo "  $message"                               >&2
    echo "  Code : $code_sortie"                    >&2
    echo "  Arrêt du programme."                    >&2
    echo "======================================" >&2
    echo ""                                          >&2

    exit "$code_sortie"
}
