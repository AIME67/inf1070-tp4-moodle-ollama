#!/bin/bash
# Prépare (ou réinitialise) le réseau lmsnet et les conteneurs bd, moodle et ollama.
# À exécuter sur la machine hôte, depuis n'importe quel répertoire.

# Se placer dans le répertoire du script (remise/scripts/hote)
cd "$(dirname "$0")" || exit 1
HOTE=$(pwd)
REMISE=$(cd ../.. && pwd)
DOCKERFILE_DIR=$(cd ../../../dockerfile && pwd)

# Arrêter les conteneurs en cours (ollama, moodle et bd) - s'il y a lieu
podman stop --ignore ollama moodle bd > /dev/null 2>&1

# Supprimer tous les conteneurs (ollama, moodle et bd) - s'il y a lieu
podman rm --ignore --force ollama moodle bd > /dev/null 2>&1

# Supprimer le réseau lmsnet - s'il y a lieu
podman network rm --force lmsnet > /dev/null 2>&1

# Supprimer image podman  inf1070a26tp4_img - s'il y a lieu
podman rmi --ignore --force inf1070a26tp4_img > /dev/null 2>&1

# Créer le fichier Dockerfileperso avec la commande sed
sed -f "$DOCKERFILE_DIR/perso.sed" "$DOCKERFILE_DIR/Dockerfile" > "$DOCKERFILE_DIR/Dockerfileperso"

# Créer image podman  inf1070a26tp4_img
cd "$DOCKERFILE_DIR" || exit 1
podman build -t inf1070a26tp4_img -f Dockerfileperso .

# Créer le réseau lmsnet
podman network create --subnet 10.91.0.0/29 lmsnet

# Les conteneurs se créent à partir du répertoire remise/
cd "$REMISE" || exit 1
mkdir -p mysql html scripts/bd scripts/moodle/apache2 scripts/moodle/php scripts/ollama

# Créer le conteneur bd dans le réseau
podman run -dt --mount "type=bind,source=$REMISE/mysql,target=/var/lib/mysql" \
    --mount "type=bind,source=$REMISE/scripts/bd,target=/opt" --expose 3306 \
    --name bd --hostname bd --network lmsnet inf1070a26tp4_img

# Créer le conteneur moodle dans le réseau
podman run -dt --mount "type=bind,source=$REMISE/html,target=/var/www/html" \
    --mount "type=bind,source=$REMISE/scripts/moodle/apache2,target=/etc/apache2" \
    --mount "type=bind,source=$REMISE/scripts/moodle/php,target=/etc/php" \
    --mount "type=bind,source=$REMISE/scripts/moodle,target=/opt" -p 8080:80 -p 8443:443 \
    --name moodle --hostname moodle --network lmsnet inf1070a26tp4_img

# Créer le conteneur ollama dans le réseau
podman run -dt --name ollama --hostname ollama \
    --mount "type=bind,source=$REMISE/scripts/ollama,target=/opt" \
    -e OLLAMA_HOST=0.0.0.0 -p 11434:11434 \
    --network lmsnet inf1070a26tp4_img

# Affichage des conteneurs en cours d'exécution
echo
podman ps
echo

#####################################################################
# Ajouter les commandes necessaires pour executer les autres scripts #
#####################################################################

# S'assurer que les scripts ont les bonnes permissions
chmod +x "$HOTE"/../*.sh "$HOTE"/../*/*.sh
