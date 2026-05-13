#!/bin/bash

# /// verifier si le pid existe ou non (valider pid)))////////

validate_pid() {
    local pid=$1

    # Vérifier si le paramètre est vide
    if [ -z "$pid" ]; then
        return 101
    fi

    # Vérifier si le PID existe
    if ps -p "$pid" > /dev/null 2>&1; then
        return 0   # PID valide
    else
        return 1   # PID invalide
    fi
}

#   ///// list  et afficher les processus avec " tri , filtre utilisateur ,limite du nombre de results ' ////////


list_processes() {
    local sort=$1
    local limit=$2
    local user=$3

    # commande de base : on construit le pipeline sans eval
    local ps_output
    ps_output=$(ps -eo pid,user,%cpu,%mem,comm --no-headers)

    # filtrage utilisateur
    if [ -n "$user" ]; then
        ps_output=$(echo "$ps_output" | awk -v u="$user" '$2 == u')
    fi

    # tri
    case "$sort" in
        cpu)
            ps_output=$(echo "$ps_output" | sort -k3 -rn)
            ;;
        mem)
            ps_output=$(echo "$ps_output" | sort -k4 -rn)
            ;;
        pid)
            ps_output=$(echo "$ps_output" | sort -k1 -n)
            ;;
    esac

    # header
    echo "PID   USER   CPU   MEM   COMMAND"

    # limitation des résultats
    if [ -n "$limit" ]; then
        echo "$ps_output" | head -n "$limit"
    else
        echo "$ps_output"
    fi
}



##  //// """ search processus  ////

search_process() {
    local type=$1
    local value=$2

    # Vérification des paramètres
    if [ -z "$type" ] || [ -z "$value" ]; then
        log_error "[ERROR 101] search_process : paramètres manquants (type=$type, value=$value)"
        return 101
    fi

    local result=""

    case "$type" in

        name)
            result=$(ps -eo pid,user,%cpu,%mem,comm --no-headers | grep -i "$value")
            ;;

        pid)
            result=$(ps -p "$value" -o pid,user,%cpu,%mem,comm --no-headers 2>/dev/null)
            ;;

        user)
            result=$(ps -u "$value" -o pid,user,%cpu,%mem,comm --no-headers 2>/dev/null)
            ;;

        *)
            log_error "[ERROR 100] search_process : type de recherche invalide → $type"
            return 100
            ;;
    esac

    # Supprimer ligne grep si type=name
    if [ "$type" == "name" ]; then
        result=$(echo "$result" | grep -v grep)
    fi

    # Vérifier si résultat vide
    if [ -z "$result" ]; then
        log_info "search_process : aucun processus trouvé pour $type=$value"
        echo "No process found"
        return 104
    fi

    # Affichage propre
    echo "PID   USER   CPU   MEM   COMMAND"
    echo "$result"
}

## /////  detection des processus qui consomment beaucoup de CPU et mémoire ///

detect_heavy_processes() {
    local cpu_threshold=${1:-50}
    local mem_threshold=${2:-50}
    local limit=$3

    # Vérification des seuils
    if ! [[ "$cpu_threshold" =~ ^[0-9]+(\.[0-9]+)?$ ]] || ! [[ "$mem_threshold" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
        log_error "[ERROR 101] detect_heavy_processes : seuils invalides (cpu=$cpu_threshold, mem=$mem_threshold)"
        return 101
    fi

    local result

    # Récupération et filtrage
    result=$(ps -eo pid,user,%cpu,%mem,comm --no-headers | \
        awk -v cpu="$cpu_threshold" -v mem="$mem_threshold" \
        '$3 > cpu || $4 > mem')

    # Vérifier si aucun résultat
    if [ -z "$result" ]; then
        log_info "detect_heavy_processes : aucun processus lourd détecté (cpu>${cpu_threshold}% ou mem>${mem_threshold}%)"
        echo "No heavy processes found"
        return 104
    fi

    log_warning "detect_heavy_processes : processus lourds détectés"

    # Affichage avec header
    echo "PID   USER   CPU   MEM   COMMAND"

    # Limitation des résultats
    if [ -n "$limit" ]; then
        echo "$result" | head -n "$limit"
    else
        echo "$result"
    fi
}

 # ///////////   kill les process //////

kill_process() {
    local pid=$1
    local mode=${2:-normal}

    # Vérification paramètre
    if [ -z "$pid" ]; then
        handle_error "[ERROR 101] kill_process : PID manquant" 101
    fi

    # Vérifier que PID est un nombre
    if ! [[ "$pid" =~ ^[0-9]+$ ]]; then
        handle_error "[ERROR 102] kill_process : format PID invalide → $pid" 102
    fi

    # Vérifier existence du processus
    validate_pid "$pid"
    if [ $? -ne 0 ]; then
        handle_error "[ERROR 104] kill_process : processus introuvable → PID $pid" 104
    fi

    # Protection
    if [ "$pid" -eq 1 ]; then
        handle_error "[ERROR 103] kill_process : impossible de tuer le processus init" 103
    fi

    # Choix du signal
    if [ "$mode" == "force" ]; then
        kill -9 "$pid" 2>/dev/null
    else
        kill -15 "$pid" 2>/dev/null
    fi

    # Vérifier si kill a réussi
    sleep 1
    if ps -p "$pid" > /dev/null 2>&1; then
        log_error "[ERROR 105] kill_process : échec de la terminaison du processus $pid"
        return 105
    else
        log_info "kill_process : processus $pid terminé avec succès (mode=$mode)"
        echo "SUCCESS: process $pid terminated"
        return 0
    fi
}

# ///////////   stop process //////

stop_process() {
    local pid=$1

    # Vérifier paramètre
    if [ -z "$pid" ]; then
        handle_error "[ERROR 101] stop_process : PID manquant" 101
    fi

    # Vérifier format
    if ! [[ "$pid" =~ ^[0-9]+$ ]]; then
        handle_error "[ERROR 102] stop_process : format PID invalide → $pid" 102
    fi

    # Vérifier existence
    validate_pid "$pid"
    if [ $? -ne 0 ]; then
        handle_error "[ERROR 104] stop_process : processus introuvable → PID $pid" 104
    fi

    # Protection système
    if [ "$pid" -eq 1 ]; then
        handle_error "[ERROR 103] stop_process : impossible d'arrêter le processus init" 103
    fi

    # Stop processus
    kill -STOP "$pid" 2>/dev/null

    # Vérification
    if ps -o stat= -p "$pid" | grep -q "T"; then
        log_info "stop_process : processus $pid suspendu avec succès"
        echo "SUCCESS: process $pid stopped"
        return 0
    else
        log_error "[ERROR 105] stop_process : échec de la suspension du processus $pid"
        return 105
    fi
}

# ///////////   resume  process //////

resume_process() {
    local pid=$1

    # Vérifier paramètre
    if [ -z "$pid" ]; then
        handle_error "[ERROR 101] resume_process : PID manquant" 101
    fi

    # Vérifier format
    if ! [[ "$pid" =~ ^[0-9]+$ ]]; then
        handle_error "[ERROR 102] resume_process : format PID invalide → $pid" 102
    fi

    # Vérifier existence
    validate_pid "$pid"
    if [ $? -ne 0 ]; then
        handle_error "[ERROR 104] resume_process : processus introuvable → PID $pid" 104
    fi

    # Protection système
    if [ "$pid" -eq 1 ]; then
        handle_error "[ERROR 103] resume_process : impossible de reprendre le processus init" 103
    fi

    # Vérifier si processus est stoppé
    local status
    status=$(ps -o stat= -p "$pid")

    if ! echo "$status" | grep -q "T"; then
        log_error "[ERROR 105] resume_process : le processus $pid n'est pas suspendu"
        return 105
    fi

    # Reprendre processus
    kill -CONT "$pid" 2>/dev/null

    # Vérification
    sleep 1
    status=$(ps -o stat= -p "$pid")

    if echo "$status" | grep -q "T"; then
        log_error "[ERROR 105] resume_process : échec de la reprise du processus $pid"
        return 105
    else
        log_info "resume_process : processus $pid repris avec succès"
        echo "SUCCESS: process $pid resumed"
        return 0
    fi
}

# ///// 'get process info //

get_process_info() {
    local pid=$1

    # Vérifier paramètre
    if [ -z "$pid" ]; then
        handle_error "[ERROR 101] get_process_info : PID manquant" 101
    fi

    # Vérifier format
    if ! [[ "$pid" =~ ^[0-9]+$ ]]; then
        handle_error "[ERROR 102] get_process_info : format PID invalide → $pid" 102
    fi

    # Vérifier existence
    validate_pid "$pid"
    if [ $? -ne 0 ]; then
        handle_error "[ERROR 104] get_process_info : processus introuvable → PID $pid" 104
    fi

    # Récupérer infos
    local result
    result=$(ps -p "$pid" -o pid=,user=,%cpu=,%mem=,comm=)

    # Vérifier résultat
    if [ -z "$result" ]; then
        log_error "[ERROR 105] get_process_info : impossible de récupérer les infos du PID $pid"
        return 105
    fi

    # Formatage propre
    echo "----- PROCESS INFO -----"
    echo "$result" | awk '{
        printf "PID: %s\nUSER: %s\nCPU: %s%%\nMEM: %s%%\nCOMMAND: %s\n",
        $1, $2, $3, $4, $5
    }'
}

# /// monitor local process en temps réel ///

monitor_local_processes() {
    local interval=${1:-2}
    local duration=${2:-10}

    # Vérification paramètres
    if ! [[ "$interval" =~ ^[0-9]+$ ]] || ! [[ "$duration" =~ ^[0-9]+$ ]]; then
        log_error "[ERROR 101] monitor_local_processes : paramètres invalides (interval=$interval, duration=$duration)"
        return 101
    fi

    log_info "monitor_local_processes : démarrage (interval=${interval}s, duration=${duration}s)"

    local count=0

    while [ $count -lt $duration ]; do

        clear
        echo "----- PROCESS MONITOR -----"
        echo "Update: $((count+1)) / $duration"
        echo "Interval: ${interval}s"
        echo

        # Affichage des processus (top 10 CPU)
        echo "PID   USER   CPU   MEM   COMMAND"
        ps -eo pid,user,%cpu,%mem,comm --sort=-%cpu | head -n 11

        sleep "$interval"

        ((count++))
    done

    log_info "monitor_local_processes : surveillance terminée"
    echo "Monitoring finished."
}
