# 🧠 AGENTS.md — ProcessGuard Integration (REAL PROJECT)

## 📌 STRUCTURE RÉELLE

```
ProcessGuard-Project/
│
├── processguard.sh          → Point d'entrée unique
│
└── modules/
    ├── process.sh           → Gestion des processus
    ├── monitoring.sh        → Surveillance système
    └── LogLogErreur.sh      → Logs + Erreurs (fusionnés)
```

---

## ✅ CORRECTIONS APPLIQUÉES

### 🔹 LogLogErreur.sh

| Problème | Correction |
|---|---|
| `LOG_DIR="./logs"` | → `/var/log/processguard` avec fallback `./logs` si pas root |
| `LOG_FILE` incorrect | → `/var/log/processguard/history.log` |
| Pas de `log_warning` | → Fonction ajoutée |
| Pas de redirection globale | → `exec > >(tee -a "$LOG_FILE") 2>&1` dans `init_log()` |

Format log garanti :
```
DATE : USER : TYPE : MESSAGE
```

---

### 🔹 process.sh

| Problème | Correction |
|---|---|
| `eval "$cmd"` dans `list_processes` | → Pipeline `ps \| awk \| sort` sans eval |
| `case "$1"` au bas du fichier | → Supprimé (s'exécutait à chaque `source`) |
| `echo "Error: ..."` critiques | → Remplacés par `handle_error` / `log_error` |
| Encodage CRLF `\r\n` | → Converti en LF `\n` |

---

### 🔹 monitoring.sh

| Problème | Correction |
|---|---|
| `monitor_system` appelé en bas du fichier | → Supprimé (s'exécutait à chaque `source`) |
| Seuils hardcodés à `80` dans `alert_on_threshold` | → Utilise `$cpu_limit` / `$memory_limit` |
| Alertes avec `echo` brut | → `log_warning` pour toutes les alertes |
| Pas de lien avec `process.sh` | → `alert_on_threshold` appelle `detect_heavy_processes` |

---

### 🔹 processguard.sh

| Problème | Correction |
|---|---|
| Pas de shebang `#!/bin/bash` | → Ajouté |
| Aucun `source` des modules | → `source modules/LogLogErreur.sh / process.sh / monitoring.sh` |
| Pas de `main()` | → Créée, seul point d'entrée via `main "$@"` |
| Option `--heavy` (inexistante) | → Corrigée en `--detect-heavy` |
| `--monitor` appelait `monitor_local_processes` | → Redirigé vers `monitor_system` |
| `echo "Error"` pour options inconnues | → `handle_error` avec code `100` |
| `check_permissions` appelé au mauvais moment | → Appelé dans `main()` après `init_log` |

---

## 🔗 FLUX D'EXÉCUTION

```
Utilisateur
    ↓
processguard.sh  →  main()
    ↓
parse_options()     → OPTION + PARAMS définis
    ↓
init_log()          → /var/log/processguard/history.log + tee
    ↓
check_permissions() → root requis si --restore / --rotate-logs / etc.
    ↓
dispatch_action()   → appelle la bonne fonction selon OPTION
    ↓
modules/
 ├── process.sh     → list / search / kill / stop / resume / info / detect-heavy
 ├── monitoring.sh  → monitor / background-monitor / monitor-local
 └── LogLogErreur.sh → log_info / log_warning / log_error / handle_error
```

---

## 🧪 VALIDATION — OPTIONS SUPPORTÉES

| Commande | Fonction appelée | Module |
|---|---|---|
| `--list [sort] [limit] [user]` | `list_processes` | process.sh |
| `--search <type> <value>` | `search_process` | process.sh |
| `--kill <pid> [mode]` | `kill_process` | process.sh |
| `--stop <pid>` | `stop_process` | process.sh |
| `--resume <pid>` | `resume_process` | process.sh |
| `--info <pid>` | `get_process_info` | process.sh |
| `--detect-heavy [cpu] [mem] [limit]` | `detect_heavy_processes` | process.sh |
| `--monitor` | `monitor_system` | monitoring.sh |
| `--background-monitor` | `start_background_monitor` | monitoring.sh |
| `--monitor-local [interval] [duration]` | `monitor_local_processes` | process.sh |
| `--log-info <msg>` | `log_info` | LogLogErreur.sh |
| `--log-warning <msg>` | `log_warning` | LogLogErreur.sh |
| `--log-error <msg>` | `log_error` | LogLogErreur.sh |
| `--rotate-logs` | `rotate_logs` | LogLogErreur.sh |
| `--archive-logs [date]` | `archive_logs_by_date` | LogLogErreur.sh |
| `--clear-logs [jours]` | `clear_old_logs` | LogLogErreur.sh |
| `--export-logs <dest> [filtre]` | `export_logs` | LogLogErreur.sh |
| `--help` / `-h` | `show_help` | processguard.sh |
| `--restore` / `-r` | `restore_defaults` | processguard.sh |
| `-f / -t / -s` | `handle_fork/thread/subshell` | processguard.sh |

---

## 🚀 EXEMPLES D'UTILISATION

```bash
./processguard.sh --list
./processguard.sh --list cpu 10
./processguard.sh --search name bash
./processguard.sh --search pid 1234
./processguard.sh --kill 1234
./processguard.sh --kill 1234 force
./processguard.sh --detect-heavy
./processguard.sh --detect-heavy 70 60 5
./processguard.sh --monitor
./processguard.sh --background-monitor
./processguard.sh --monitor-local 3 20
./processguard.sh --log-info "test message"
```

---

## 📌 CODES D'ERREUR

| Code | Signification |
|---|---|
| `100` | Option inconnue |
| `101` | Paramètre manquant ou invalide |
| `102` | Format invalide (PID non numérique) |
| `103` | Permissions insuffisantes |
| `104` | Ressource introuvable (PID, fichier) |
| `105` | Opération échouée |

---

## 📌 NOTE FINALE

Le problème était l'intégration, pas la logique.  
Les modules ont été **connectés**, pas réécrits.
