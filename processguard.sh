LOG_DIR="./logs"
MODE="normal"
PARAMS=()
OPTION=""

parse_options() {
    # Vérifier qu'au moins une option est donnée
    if [[ $# -lt 1 ]]; then
        echo "Error: no option provided"
        exit 1
    fi

    OPTION="$1"
    shift

    PARAMS=("$@")
    
    if [[ "$OPTION" != -* ]]; then
        echo "Erreur : option invalide"
        exit 1
    fi

    # Vérifier s'il y a trop d'options (cas interdit)
    OPTIONS_COUNT=0
    for arg in "$OPTION" "$@"; do
        if [[ "$arg" == -* ]]; then
            ((OPTIONS_COUNT++))
        fi
    done

    if [[ $OPTIONS_COUNT -gt 1 ]]; then
        echo "Error: only one option allowed at a time"
        exit 1
    fi
}

check_permissions() {

    if [[ "$OPTION" == "-r" ]]; then
        if [[ "$EUID" -ne 0 ]]; then
            echo "Error: -r (restore) requires administrator privileges"
            exit 1
        fi
    fi
}

show_help() {
cat << EOF

        ----- PROCESSGUARD DOCUMENTATION -----

NOM
    ProcessGuard - Outil de gestion des processus, monitoring et contrôle système

DESCRIPTION
    ProcessGuard est un outil en Bash permettant de :
    - gérer les processus système
    - surveiller l'activité du système
    - exécuter des actions avec différents modes (fork, thread, subshell)
    - gérer les logs et la configuration système

UTILISATION
    ./processguard.sh [option] [paramètres]


            * OPTIONS UTILISATEUR *

-h, --help
    Affiche cette aide
    Paramètre : aucun

-f
    Exécution via fork (création de processus fils)
    Paramètre : PID ou liste de tâches

-t
    Exécution via thread (arrière-plan)
    Paramètre : PID ou nom de processus

-s
    Exécution dans un sous-shell isolé
    Paramètre : optionnel

-l, --config-log
    Définit le répertoire de stockage des logs
    Paramètre : chemin du dossier

-r, --restore
    Réinitialise la configuration par défaut
    Paramètre : aucun
    Note : nécessite des privilèges administrateur

--mode
    Change le mode du système
    Paramètre : normal | safe | strict | debug


            * GESTION DES PROCESSUS *

--list
    Affiche la liste des processus actifs

--search
    Recherche un processus spécifique
    Paramètre : nom ou PID

--kill
    Termine un processus
    Paramètre : PID

--detect-heavy
    Détecte les processus consommant beaucoup de ressources


            * MONITORING SYSTÈME *

--monitor
    Active la surveillance système

--watch
    Suivi du système en temps réel

--unmonitor
    Désactive la surveillance


            * GESTION DES LOGS *

--log-info
    Ajoute un message d'information dans les logs
    Paramètre : message

--log-error
    Ajoute un message d'erreur dans les logs
    Paramètre : message

--archive-log
    Archive les fichiers de logs

--view-log
    Affiche les logs


            * RÈGLES GÉNÉRALES *

- Une seule option principale est autorisée par exécution
- Certains paramètres sont obligatoires selon l'option
- Certaines actions nécessitent des droits administrateur
- Toutes les actions passent par un contrôle de sécurité automatique


* EXEMPLES *

./processguard.sh -h
./processguard.sh --list
./processguard.sh --kill 1234
./processguard.sh --monitor
./processguard.sh --mode safe
./processguard.sh --config-log ./logs
./processguard.sh -f 1234

EOF
}

handle_fork() {

    echo "Execution en mode fork..."

    (
        echo "Processus fils cree avec PID : $$"
        dispatch_action
    )
}

handle_thread() {

    echo "Execution en mode thread (background)..."
    dispatch_action &
    wait
}

handle_subshell() {

    echo "Execution dans un sous-shell..."

    (
        dispatch_action
    )
}

execute_with_mode() {

    case "$OPTION" in
        -f)
            handle_fork
            ;;
        -t)
            handle_thread
            ;;
        -s)
            handle_subshell
            ;;
        *)
            dispatch_action
            ;;
    esac
}

restore_defaults() {

    echo " RESTAURATION SYSTEME PROCESSGUARD "
    check_permissions
    if [[ ! -d "./logs" ]]; then
        mkdir -p ./logs
        echo "Dossier logs cree."
    fi

    if [[ ! -d "./config" ]]; then
        mkdir -p ./config
        echo "Dossier config cree."
    fi

    rm -f ./config/temp.conf
    cat > ./config/default.conf << EOF
            MODE=normal
            LOG_DIR=./logs
            SECURITY_LEVEL=medium
EOF

    MODE="normal"
    LOG_DIR="./logs"

    echo "Systeme restaure avec succes."
    echo "Mode : $MODE"
    echo "Logs : $LOG_DIR"
}

archive_logs() {

    echo "     ARCHIVAGE DES LOGS     "

    if [[ ! -d "$LOG_DIR" ]]; then
        echo "Erreur: dossier logs introuvable"
        exit 1
    fi

    ARCHIVE_NAME="logs_archive_$(date +%Y%m%d_%H%M%S).tar.gz"

    tar -czf "$ARCHIVE_NAME" "$LOG_DIR"

    if [[ $? -eq 0 ]]; then #? c'est le résultat de la dernière commande , 0 vaut le succès.
        echo "Logs archivés avec succès : $ARCHIVE_NAME"
    else
        echo "Erreur lors de l'archivage des logs"
        exit 1
    fi
}


