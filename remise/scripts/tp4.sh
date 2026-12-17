#!/bin/bash
# Automatise toute l'installation du TP4 en appelant les autres scripts.
# À exécuter sur la machine hôte : ./tp4.sh (depuis remise/scripts)

BLEU="\e[1;38;5;45m"
RESET="\e[0m"   # pour revenir à la couleur normale

set -euo pipefail

# Se placer dans le répertoire du script (remise/scripts)
cd "$(dirname "$0")"
SCRIPTS=$(pwd)
REMISE=$(cd .. && pwd)

titre() {
    echo -e "${BLEU}\n---------------------"
    echo -e "$1"
    echo -e "---------------------\n${RESET}"
}

# Attendre que systemd soit prêt dans un conteneur
attendre() {
    until podman exec "$1" systemctl is-system-running > /dev/null 2>&1 ||
          podman exec "$1" systemctl is-system-running 2>/dev/null | grep -q degraded; do
        sleep 1
    done
}

# Exécuter ce script sur l'hôte
titre "PRÉPARATION DU RÉSEAU"
"$SCRIPTS/hote/prep_reseau.sh"

# Exécuter ce script sur le conteneur bd
# (install_mysql.sh crée aussi les comptes avec /opt/comptes.sql)
titre "INSTALLATION DE MYSQL 8.4"
attendre bd
podman exec bd bash /opt/install_mysql.sh

# Executer les scripts sur le conteneur moodle
titre "INSTALLATION DE MOODLE 5.3"
# Fichiers de configuration rendus accessibles dans /var/www/html du conteneur
for f in 000-default.conf cli_php.ini apache_php.ini config.php; do
    if [ -f "$SCRIPTS/html/$f" ]; then
        cp "$SCRIPTS/html/$f" "$REMISE/html/$f"
    fi
done
attendre moodle
podman exec moodle bash /opt/install_moodle.sh

# Executer les scripts sur le conteneur ollama
titre "INSTALLATION DE OLLAMA"
attendre ollama
podman exec ollama bash /opt/install_ollama.sh

titre "INSTALLATION TERMINÉE"
podman ps
