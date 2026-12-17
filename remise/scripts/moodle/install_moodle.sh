#!/bin/bash
# Installe Apache, PHP 8.4 et Moodle 5.3 dans le conteneur moodle.
# À exécuter dans le conteneur moodle, en tant que root.
# Les fichiers 000-default.conf, cli_php.ini, apache_php.ini et config.php
# doivent avoir été copiés dans /var/www/html (fait par tp4.sh).

export DEBIAN_FRONTEND=noninteractive
COURRIEL="admin@example.com"

#Installer apache 2 et php 8.4
apt-get update -q
apt-get upgrade -y -q
apt-get install -y -q apache2 php8.4 libapache2-mod-php8.4 php-composer-pcre php-curl \
    php-gd php-intl php-json php-ldap php-mbstring \
    php-net-socket php-mysql php-pgsql php-soap php-tokenizer \
    php-xml php-xmlrpc php-zip php-bcmath

#Demarrer le serveur apache (service apache2)
systemctl enable --now apache2

# Configuration d'apache (DocumentRoot = /var/www/html/moodle/public)
cp /var/www/html/000-default.conf /etc/apache2/sites-enabled/000-default.conf

# Configuration de php (max_input_vars, post_max_size, upload_max_filesize)
# On copie les fichiers remis s'ils existent ; sinon, on modifie les php.ini avec sed.
if [ -f /var/www/html/cli_php.ini ] && [ -f /var/www/html/apache_php.ini ]; then
    cp /var/www/html/cli_php.ini /etc/php/8.4/cli/php.ini
    cp /var/www/html/apache_php.ini /etc/php/8.4/apache2/php.ini
else
    for ini in /etc/php/8.4/cli/php.ini /etc/php/8.4/apache2/php.ini; do
        sed -i -e 's/^;\?[[:space:]]*max_input_vars[[:space:]]*=.*/max_input_vars = 25000/' \
               -e 's/^post_max_size[[:space:]]*=.*/post_max_size = 2G/' \
               -e 's/^upload_max_filesize[[:space:]]*=.*/upload_max_filesize = 2G/' "$ini"
    done
fi

# Recharger la configuration d'apache
systemctl restart apache2

# Telecharger moodle (seulement s'il n'est pas déjà là)
cd /var/www/html || exit 1
if [ ! -d moodle ]; then
    wget -q -O moodle.zip https://github.com/moodle/moodle/archive/refs/tags/v5.3.1.zip
    unzip -q moodle.zip
    mv moodle-5.3.1 moodle
    rm -f moodle.zip
fi

# Dossier des données de moodle, appartenant à www-data
mkdir -p /var/www/html/moodledata
chown -R www-data:www-data /var/www/html/moodledata /var/www/html/moodle

# Copier le fichier config.php
cp /var/www/html/config.php /var/www/html/moodle/config.php
chown www-data:www-data /var/www/html/moodle/config.php

# executer la commande d'installation (seulement si moodle n'est pas déjà installé)
cd /var/www/html/moodle || exit 1
if ! sudo -u www-data php admin/cli/isinstalled.php > /dev/null 2>&1; then
    sudo -u www-data php admin/cli/install_database.php --adminpass=MoodleInf1070 \
        --adminemail="$COURRIEL" --agree-license \
        --fullname="TP4 INF1070 A2026" --shortname="Tp4lms"
fi

systemctl restart apache2
