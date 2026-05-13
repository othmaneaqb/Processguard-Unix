# 🧪 TESTING.md — Guide de test ProcessGuard

## ⚙️ PRÉREQUIS

Avant de tester, vérifier que :

```bash
# 1. Le script principal est exécutable
chmod +x processguard.sh

# 2. Les modules sont lisibles
chmod +r modules/*.sh

# 3. Bash version ≥ 4
bash --version

# 4. Créer le dossier de logs si vous êtes root (sinon ./logs est utilisé en fallback)
sudo mkdir -p /var/log/processguard
sudo chmod 777 /var/log/processguard
```

> ⚠️ **Sans root** : les logs seront écrits dans `./logs/history.log` automatiquement.

---

## 🚀 LANCEMENT RAPIDE

```bash
cd ProcessGuard-Project
bash processguard.sh --help
```

Résultat attendu : affichage de toute la documentation des options.

---

## 📋 TESTS PAR FONCTIONNALITÉ

---

### 1️⃣ AIDE

```bash
bash processguard.sh --help
bash processguard.sh -h
```

✅ Attendu : la documentation complète s'affiche, pas d'erreur.

---

### 2️⃣ --list (lister les processus)

```bash
# Liste simple de tous les processus
bash processguard.sh --list

# Triés par CPU
bash processguard.sh --list cpu

# Triés par mémoire, limité à 5 résultats
bash processguard.sh --list mem 5

# Filtré par utilisateur (remplacer "root" par votre user)
bash processguard.sh --list cpu 10 root
```

✅ Attendu : tableau avec colonnes `PID USER CPU MEM COMMAND`.

---

### 3️⃣ --search (rechercher un processus)

```bash
# Recherche par nom
bash processguard.sh --search name bash

# Recherche par PID (remplacer 1 par un PID valide)
bash processguard.sh --search pid 1

# Recherche par utilisateur
bash processguard.sh --search user root
```

✅ Attendu : ligne(s) correspondantes ou message `No process found`.

```bash
# Test erreur : type invalide
bash processguard.sh --search invalid toto
```

❌ Attendu : erreur avec code 100.

---

### 4️⃣ --kill (terminer un processus)

> ⚠️ Tester sur un processus de test, pas sur un processus système.

```bash
# Lancer un processus de test
sleep 999 &
TEST_PID=$!
echo "PID de test : $TEST_PID"

# Kill normal (SIGTERM)
bash processguard.sh --kill $TEST_PID

# Kill forcé (SIGKILL)
sleep 999 &
TEST_PID=$!
bash processguard.sh --kill $TEST_PID force
```

✅ Attendu : `SUCCESS: process <PID> terminated`

```bash
# Test erreur : PID inexistant
bash processguard.sh --kill 99999
```

❌ Attendu : erreur handle_error avec code 104.

```bash
# Test erreur : PID invalide (pas un nombre)
bash processguard.sh --kill abc
```

❌ Attendu : erreur avec code 102.

---

### 5️⃣ --stop et --resume (suspendre / reprendre)

```bash
# Lancer un processus de test
sleep 999 &
TEST_PID=$!

# Suspendre
bash processguard.sh --stop $TEST_PID

# Vérifier qu'il est suspendu (état T)
ps -o stat= -p $TEST_PID

# Reprendre
bash processguard.sh --resume $TEST_PID

# Nettoyer
kill $TEST_PID
```

✅ Attendu :
- `--stop` → `SUCCESS: process <PID> stopped`
- `--resume` → `SUCCESS: process <PID> resumed`

---

### 6️⃣ --info (informations d'un processus)

```bash
# Infos sur le processus courant
bash processguard.sh --info $$

# Infos sur le PID 1 (init/systemd)
bash processguard.sh --info 1
```

✅ Attendu : bloc formaté avec PID, USER, CPU%, MEM%, COMMAND.

---

### 7️⃣ --detect-heavy (processus gourmands)

```bash
# Avec seuils par défaut (CPU>50% ou MEM>50%)
bash processguard.sh --detect-heavy

# Seuils bas pour forcer la détection
bash processguard.sh --detect-heavy 1 1

# Seuils bas + limite de 5 résultats
bash processguard.sh --detect-heavy 1 1 5
```

✅ Attendu : liste des processus lourds ou `No heavy processes found`.

---

### 8️⃣ --monitor (surveillance en temps réel)

> ⚠️ Boucle infinie — arrêter avec `Ctrl+C`

```bash
bash processguard.sh --monitor
```

✅ Attendu : boucle affichant CPU / Mémoire / Disque toutes les 5 secondes avec alertes si dépassement de seuil.

---

### 9️⃣ --monitor-local (surveillance des processus)

```bash
# Intervalle 3s, 5 cycles
bash processguard.sh --monitor-local 3 5
```

✅ Attendu : 5 rafraîchissements avec top 10 processus par CPU.

---

### 🔟 --background-monitor (arrière-plan)

```bash
bash processguard.sh --background-monitor
echo "PID monitor : $!"

# Arrêter manuellement après vérification
kill $!
```

✅ Attendu : message `Monitoring démarré en arrière-plan (PID: ...)`, retour immédiat au shell.

---

### 1️⃣1️⃣ LOGS

```bash
# Écrire un log info
bash processguard.sh --log-info "Test de log info"

# Écrire un log warning
bash processguard.sh --log-warning "Test de warning"

# Écrire un log erreur
bash processguard.sh --log-error "Test de log erreur"
```

✅ Attendu : messages affichés et écrits dans le fichier log.

```bash
# Vérifier le fichier de log
cat /var/log/processguard/history.log
# ou si pas root :
cat ./logs/history.log
```

Format attendu de chaque ligne :
```
2026-05-11 16:00:00 : username : INFOS : Test de log info
```

---

### 1️⃣2️⃣ ROTATION / ARCHIVAGE DES LOGS (root requis)

```bash
# Rotation des logs
sudo bash processguard.sh --rotate-logs

# Archivage par date (hier par défaut)
sudo bash processguard.sh --archive-logs

# Archivage d'une date précise
sudo bash processguard.sh --archive-logs 2026-05-10

# Supprimer logs de plus de 7 jours
sudo bash processguard.sh --clear-logs 7
```

---

### 1️⃣3️⃣ EXPORT DES LOGS

```bash
# Export complet
bash processguard.sh --export-logs /tmp/export_all.log

# Export filtré (seulement les INFOS)
bash processguard.sh --export-logs /tmp/export_infos.log INFOS

# Export filtré (seulement les ERROR)
bash processguard.sh --export-logs /tmp/export_errors.log ERROR
```

✅ Attendu : fichier créé à la destination spécifiée.

---

### 1️⃣4️⃣ MODES D'EXÉCUTION (fork / thread / subshell)

```bash
# Fork (processus fils)
bash processguard.sh -f --list

# Thread (arrière-plan + wait)
bash processguard.sh -t --list

# Sous-shell isolé
bash processguard.sh -s --list
```

✅ Attendu : même résultat que `--list` mais avec message de mode.

---

## 🔴 TESTS D'ERREUR (codes de sortie)

```bash
# Aucune option → erreur
bash processguard.sh
echo "Code: $?"          # Attendu: 1

# Option inconnue → code 100
bash processguard.sh --foobar
echo "Code: $?"          # Attendu: 100

# Deux options → erreur
bash processguard.sh --list --kill
echo "Code: $?"          # Attendu: 1

# Option sans tiret → erreur
bash processguard.sh list
echo "Code: $?"          # Attendu: 1

# kill PID manquant → code 101
bash processguard.sh --kill
echo "Code: $?"          # Attendu: 101
```

---

## 📁 VÉRIFICATION DES LOGS APRÈS LES TESTS

```bash
# Afficher le fichier de logs complet
cat /var/log/processguard/history.log

# Filtrer les erreurs
grep ": ERROR :" /var/log/processguard/history.log

# Filtrer les warnings
grep ": WARNING :" /var/log/processguard/history.log

# Compter les lignes
wc -l /var/log/processguard/history.log
```

---

## ✅ CHECKLIST DE VALIDATION FINALE

| Test | Commande | Résultat attendu |
|---|---|---|
| Aide | `--help` | Documentation complète |
| Liste processus | `--list` | Tableau PID/USER/CPU/MEM |
| Recherche nom | `--search name bash` | Processus bash trouvés |
| Kill normal | `--kill <PID>` | SUCCESS terminé |
| Kill forcé | `--kill <PID> force` | SUCCESS terminé |
| Stop/Resume | `--stop` puis `--resume` | SUCCESS |
| Infos processus | `--info $$` | Bloc formaté |
| Détection lourds | `--detect-heavy 1 1` | Liste ou "No heavy" |
| Monitoring | `--monitor` | Boucle CPU/MEM/DISK |
| Log info | `--log-info "msg"` | Ligne dans history.log |
| Format log | `cat history.log` | `DATE : USER : TYPE : MSG` |
| Option inconnue | `--foobar` | Erreur code 100 |
| Sans option | *(aucune)* | Erreur code 1 |
