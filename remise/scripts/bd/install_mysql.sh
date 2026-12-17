#!/bin/bash
# Installe MySQL 8.4 (dépôt officiel d'Oracle) dans le conteneur bd.
# À exécuter dans le conteneur bd, en tant que root.

export DEBIAN_FRONTEND=noninteractive

# Ajouter le dépôt de MySQL (paquet fourni dans /opt)
dpkg -i /opt/mysql-apt-config_0.8.40-1_all.deb > /dev/null

# Mettre à jour les informations des dépôts et installer MySQL
apt-get update -q
apt-get install -y -q mysql-server

# Le dossier /var/lib/mysql est monté depuis l'hôte : il doit appartenir
# à l'utilisateur mysql et être vide au premier démarrage (fichier .cache retiré)
rm -f /var/lib/mysql/.cache
chown mysql:mysql /var/lib/mysql

# Démarrer le service mysql (et l'activer au démarrage)
systemctl enable mysql
systemctl restart mysql

# Attendre que le serveur MySQL réponde (au plus 60 secondes)
for _ in $(seq 60); do
    if mysqladmin ping --silent > /dev/null 2>&1 || mysqladmin -uroot -pINF1070pass ping --silent > /dev/null 2>&1; then
        break
    fi
    sleep 1
done

# Créer l'utilisateur et la base moodle, et changer le mot de passe root de MySQL.
# Seulement si root n'a pas encore de mot de passe (première installation).
if mysql -uroot -e "SELECT 1" > /dev/null 2>&1; then
    mysql -uroot < /opt/comptes.sql
fi

# Vérification
systemctl is-active mysql
