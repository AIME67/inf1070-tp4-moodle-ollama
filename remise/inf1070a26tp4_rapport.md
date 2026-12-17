# Travail pratique 4 - Rapport

## Identification

- Cours : Utilisation et administration des systèmes informatiques
- Sigle : INF1070
- Session : Automne 2026
- Groupe : `02`
- Enseignant : `Amal EL KHARRAZ`
- Auteur : `Aimé Oluwatobi Houngbo`

## 1. Construction de l'image Podman

- Fichiers fournis :
    - `dockerfile/perso.sed` : les trois substitutions demandées ;
    - `dockerfile/Dockerfileperso` : le `Dockerfile` personnalisé, produit par `sed`.
- Contenu de `perso.sed` :

```sed
s/etudiant/aime/g
s/INF1070pass/MotDePasse123/g
s/nom complet/Aimé Oluwatobi Houngbo/g
```

- Explication :
    - `s/ancien/nouveau/g` : commande de substitution de `sed` ; `g` remplace **toutes** les occurrences de chaque ligne.
    - `etudiant` devient mon identifiant personnel, remplacé ici par `aime` (nom de l'utilisateur et de son répertoire personnel dans les conteneurs).
    - `INF1070pass` devient mon mot de passe personnel, remplacé ici par `MotDePasse123` (mot de passe de cet utilisateur).
    - `nom complet` devient `Aimé Oluwatobi Houngbo` (champ commentaire de l'utilisateur).
- Commande `sed` exécutée (aussi présente dans `prep_reseau.sh`) :

```sh
sed -f perso.sed Dockerfile > Dockerfileperso
```

- `-f perso.sed` : lit les commandes de substitution dans le fichier `perso.sed`.
- `Dockerfile` : fichier d'entrée, qui n'est pas modifié.
- `> Dockerfileperso` : redirige la sortie standard de `sed` (le `Dockerfile` personnalisé) vers le fichier `Dockerfileperso`.

- Construction de l'image (dans `dockerfile/`) :

```sh
$ podman build -t inf1070a26tp4_img -f Dockerfileperso .
...
STEP 10/15: RUN useradd -m -g adm -c "Aimé Oluwatobi Houngbo" -G sudo -d /home/aime -s /bin/bash -p `(echo "MotDePasse123" |openssl passwd -1 -stdin)` aime
...
COMMIT inf1070a26tp4_img
Successfully tagged localhost/inf1070a26tp4_img:latest
```

- ✅ Vérification :

```sh
$ podman images
REPOSITORY                   TAG         IMAGE ID      CREATED             SIZE
localhost/inf1070a26tp4_img  latest      de1091a8b2ed  About a minute ago  440 MB
docker.io/library/debian     trixie      28c78786d96a  2 weeks ago         124 MB
```

## 2. Préparation du réseau virtuel

### A) Créer un réseau Podman virtuel

1. Commande `podman network...` (et sa sortie) :

**Réponse :**

```sh
$ podman network create --subnet 10.91.0.0/29 lmsnet
lmsnet
$ podman network ls
NETWORK ID    NAME        DRIVER
08c5841a266f  lmsnet      bridge
2f259bab93aa  podman      bridge
```

- `podman network create` : crée un réseau virtuel ;
- `--subnet 10.91.0.0/29` : plage de 8 adresses (10.91.0.0 à 10.91.0.7) ; 10.91.0.1 est la passerelle, et les conteneurs reçoivent 10.91.0.2 à 10.91.0.6 ;
- `lmsnet` : nom du réseau.

### B) Créer trois conteneurs : un bd, un moodle un ollama, dans le réseau.

1. Les commandes de création des conteneurs sont dans le script `prep_reseau.sh` (exécutées depuis `inf1070a26tp4/remise/`) :

```sh
$ podman run -dt --mount "type=bind,source=./mysql,target=/var/lib/mysql" \
   --mount "type=bind,source=./scripts/bd,target=/opt" --expose 3306 \
   --name bd --hostname bd --network lmsnet inf1070a26tp4_img

$ podman run -dt --mount "type=bind,source=./html,target=/var/www/html" \
   --mount "type=bind,source=./scripts/moodle/apache2,target=/etc/apache2" \
   --mount "type=bind,source=./scripts/moodle/php,target=/etc/php" \
   --mount "type=bind,source=./scripts/moodle,target=/opt" -p 8080:80 -p 8443:443 \
   --name moodle --hostname moodle --network lmsnet inf1070a26tp4_img

$ podman run -dt --name ollama --hostname ollama \
   --mount "type=bind,source=./scripts/ollama,target=/opt" \
   -e OLLAMA_HOST=0.0.0.0 -p 11434:11434 \
   --network lmsnet inf1070a26tp4_img
```

- `-d` : démarre le conteneur en arrière-plan ; `-t` : lui attribue un terminal.
- `--mount "type=bind,source=…,target=…"` : monte un dossier de l'hôte dans le conteneur ; les données sont donc conservées sur l'hôte (persistance).
- `--expose 3306` : expose le port de MySQL aux autres conteneurs du réseau, sans le publier sur l'hôte.
- `-p 8080:80` : publie le port 80 du conteneur sur le port 8080 de l'hôte (de même pour 8443 et 11434).
- `-e OLLAMA_HOST=0.0.0.0` : définit une variable d'environnement dans le conteneur.
- `--name` et `--hostname` : nom du conteneur et nom de la machine ; `--network lmsnet` : place le conteneur dans le réseau.

- ✅ Vérification :

```sh
$ podman ps
CONTAINER ID  IMAGE                               COMMAND     CREATED             STATUS             PORTS                                        NAMES
1694b01500cd  localhost/inf1070a26tp4_img:latest              About a minute ago  Up About a minute  3306/tcp                                     bd
422a54bb57a2  localhost/inf1070a26tp4_img:latest              About a minute ago  Up About a minute  0.0.0.0:8080->80/tcp, 0.0.0.0:8443->443/tcp  moodle
e37f899e4b4d  localhost/inf1070a26tp4_img:latest              About a minute ago  Up About a minute  0.0.0.0:11434->11434/tcp                     ollama
```

2. Commande `podman network...` (et sa sortie) :

**Réponse :**

```sh
$ podman network inspect lmsnet | grep -E -A 11 -B 1 'bd|moodle|ollama'
          "containers": {
               "1694b01500cd0dcac88f5683d9d99b73cff96febdfd8b8663d2b48a736af3fd3": {
                    "name": "bd",
                    "interfaces": {
                         "eth0": {
                              "subnets": [
                                   {
                                        "ipnet": "10.91.0.2/29",
                                        "gateway": "10.91.0.1"
                                   }
                              ],
                              "mac_address": "72:38:fc:23:55:37"
                         }
                    }
--
               "422a54bb57a2837814190e14f4f51ba79583e3d0b06425fe79b82320ba813e74": {
                    "name": "moodle",
                    "interfaces": {
                         "eth0": {
                              "subnets": [
                                   {
                                        "ipnet": "10.91.0.3/29",
                                        "gateway": "10.91.0.1"
                                   }
                              ],
                              "mac_address": "a2:4d:64:63:de:08"
                         }
                    }
--
               "e37f899e4b4d5bf3b79255430bed6e2e1e19a0fef4c402e844387fcff5142342": {
                    "name": "ollama",
                    "interfaces": {
                         "eth0": {
                              "subnets": [
                                   {
                                        "ipnet": "10.91.0.4/29",
                                        "gateway": "10.91.0.1"
                                   }
                              ],
                              "mac_address": "02:24:97:00:e4:c3"
                         }
                    }
```

- Les trois conteneurs sont bien dans `lmsnet` : `bd` a l'adresse 10.91.0.2, `moodle` 10.91.0.3 et `ollama` 10.91.0.4, avec la passerelle 10.91.0.1.
- `grep -E -A 11 -B 1 'bd|moodle|ollama'` garde les lignes qui contiennent un des trois noms (`-E` : expression régulière étendue, `|` = ou), avec 1 ligne avant (`-B 1`) et 11 lignes après (`-A 11`).

### C) Script `prep_reseau.sh`

- Le script `remise/scripts/hote/prep_reseau.sh` automatise toute l'étape 2. Il :
    1. arrête puis supprime les conteneurs `ollama`, `moodle` et `bd`, le réseau `lmsnet` et l'image, s'ils existent (les erreurs sont envoyées vers `/dev/null` pour ne rien afficher) ;
    2. crée `Dockerfileperso` avec `sed -f perso.sed` ;
    3. construit l'image `inf1070a26tp4_img` ;
    4. crée le réseau `lmsnet` ;
    5. crée les conteneurs `bd`, `moodle` et `ollama` (avec des chemins absolus vers les dossiers de `remise/`) ;
    6. affiche les conteneurs avec `podman ps` et rend les scripts exécutables.
- Il s'exécute depuis n'importe quel dossier, car il se place d'abord dans son propre répertoire avec `cd "$(dirname "$0")"`.

## 3. Installation de Mysql sur le conteneur bd

- Tout est automatisé dans `remise/scripts/bd/install_mysql.sh`, monté sur `/opt` dans le conteneur `bd`. Il s'exécute depuis l'hôte avec :

```sh
$ podman exec bd bash /opt/install_mysql.sh
```

- Étapes du script :
    1. `dpkg -i /opt/mysql-apt-config_0.8.40-1_all.deb` : ajoute le dépôt officiel de MySQL (Oracle), car sur Debian 13 le paquet `mysql-server` installerait sinon MariaDB.
    2. `apt-get update` puis `apt-get install -y mysql-server` : installe MySQL 8.4 ; l'option `-y` répond oui à toutes les questions (script non interactif). La variable `DEBIAN_FRONTEND=noninteractive` empêche aussi les écrans de configuration.
    3. `rm -f /var/lib/mysql/.cache` et `chown mysql:mysql /var/lib/mysql` : le dossier `/var/lib/mysql` est monté depuis l'hôte (`remise/mysql`) et appartenait à `root`. Sans ces commandes, le service échouait avec l'erreur `Can't create/write to file '/var/lib/mysql/is_writable' (OS errno 13 - Permission denied)`, car MySQL s'exécute sous l'utilisateur `mysql` et doit initialiser un dossier vide.
    4. `systemctl enable mysql` et `systemctl restart mysql` : active le service au démarrage et le démarre.
    5. Une boucle attend (au plus 60 secondes) que `mysqladmin ping` réponde.
    6. `mysql -uroot < /opt/comptes.sql` : crée la base `moodle` et l'utilisateur `moodle` (accessible depuis le réseau `10.91.0.0/29`), et donne le mot de passe `INF1070pass` au compte `root` de MySQL. La redirection `<` envoie le contenu de `comptes.sql` sur l'entrée standard de `mysql`. Cette étape ne s'exécute que si `root` n'a pas encore de mot de passe, pour que le script puisse être relancé sans erreur.

- ✅ Vérification du service :

```sh
$ podman exec bd systemctl status mysql --no-pager | head -5
● mysql.service - MySQL Community Server
     Loaded: loaded (/usr/lib/systemd/system/mysql.service; enabled; preset: enabled)
     Active: active (running) since Sat 2026-12-12 09:04:09 EST; 2min 40s ago
 Invocation: 09fce2b999bf4a369a91b3e205ff3377
       Docs: man:mysqld(8)
```

- ✅ Vérification des comptes et de la base :

```sh
$ podman exec bd mysql -uroot -pINF1070pass -e "SELECT user, host FROM mysql.user; SHOW DATABASES;"
mysql: [Warning] Using a password on the command line interface can be insecure.
user	host
moodle	10.91.0.0/29
mysql.infoschema	localhost
mysql.session	localhost
mysql.sys	localhost
root	localhost
Database
information_schema
moodle
mysql
performance_schema
sys
```

- L'utilisateur `moodle` existe pour le réseau `10.91.0.0/29`, et la base `moodle` est créée.

## 4. Installation de moodle 5.3 sur le conteneur moodle

- Toute la section est automatisée dans `remise/scripts/moodle/install_moodle.sh`, monté sur `/opt` dans le conteneur `moodle`. Avant de le lancer, on copie les fichiers de configuration dans `remise/html`, monté sur `/var/www/html` dans le conteneur :

```sh
$ cp scripts/html/000-default.conf scripts/html/cli_php.ini scripts/html/apache_php.ini scripts/html/config.php html/
$ podman exec moodle bash /opt/install_moodle.sh
```

- Le script global `remise/scripts/tp4.sh` enchaîne tout le TP depuis l'hôte : `prep_reseau.sh`, `install_mysql.sh`, la copie de ces fichiers, `install_moodle.sh`, puis `install_ollama.sh`. Les sections 7 à 10 se font ensuite dans l'interface web de Moodle.

### A) Installer les paquets requis pour moodle 5.3

- Commandes (dans le script) :

```sh
apt-get update -q
apt-get upgrade -y -q
apt-get install -y -q apache2 php8.4 libapache2-mod-php8.4 php-composer-pcre php-curl \
    php-gd php-intl php-json php-ldap php-mbstring \
    php-net-socket php-mysql php-pgsql php-soap php-tokenizer \
    php-xml php-xmlrpc php-zip php-bcmath
systemctl enable --now apache2
```

- `apt-get install -y` installe Apache, PHP 8.4, le module PHP d'Apache et toutes les extensions PHP demandées par Moodle, sans demander de confirmation.
- `systemctl enable --now apache2` active le service `apache2` au démarrage et le démarre immédiatement.
- Lors de l'installation de PHP, Apache passe du module `mpm_event` au module `mpm_prefork` (`Switch to prefork`). Ce changement demande un redémarrage complet : le script utilise donc `systemctl restart apache2` (un simple `reload` laissait le service arrêté).

- ✅ Version de PHP :

```sh
$ podman exec moodle php -v
PHP 8.4.28 (cli) (built: Nov 18 2026 10:55:31) (NTS)
Copyright (c) The PHP Group
Built by Debian
Zend Engine v4.4.28, Copyright (c) Zend Technologies
    with Zend OPcache v8.4.28, Copyright (c), by Zend Technologies
```

- ✅ Service Apache :

```sh
$ podman exec moodle systemctl status apache2 --no-pager | head -5
● apache2.service - The Apache HTTP Server
     Loaded: loaded (/usr/lib/systemd/system/apache2.service; enabled; preset: enabled)
     Active: active (running) since Sat 2026-12-12 09:45:12 EST; 445ms ago
 Invocation: 20f1b755d39b43b88f24e6c58328e3bd
       Docs: https://httpd.apache.org/docs/2.4/
```

- 📷 Le site est accessible depuis la machine hôte à l'adresse `http://localhost:8080` (page par défaut d'Apache) : voir `images/4A_apache.png`.

### B) Télécharger moodle 5.3

- Commandes (dans le script, depuis `/var/www/html`) :

```sh
wget -q -O moodle.zip https://github.com/moodle/moodle/archive/refs/tags/v5.3.1.zip
unzip -q moodle.zip
mv moodle-5.3.1 moodle
rm -f moodle.zip
```

- `wget -O moodle.zip` télécharge l'archive de Moodle 5.3.1 sous le nom `moodle.zip` (`-q` : mode silencieux).
- `unzip -q` l'extrait dans le dossier `moodle-5.3.1`, que `mv` renomme `moodle`.
- Ces commandes ne s'exécutent que si le dossier `moodle` n'existe pas encore, pour que le script puisse être relancé.

### C) Configuration du serveur apache selon les spécifications moodle 5.3

- Dans `000-default.conf`, le paramètre `DocumentRoot` devient :

```apache
DocumentRoot /var/www/html/moodle/public
```

- Le fichier est remis dans `remise/scripts/html/000-default.conf`. Le script le copie au bon endroit, puis redémarre Apache :

```sh
cp /var/www/html/000-default.conf /etc/apache2/sites-enabled/000-default.conf
systemctl restart apache2
```

### D) Configuration php

- Dans `/etc/php/8.4/cli/php.ini` et `/etc/php/8.4/apache2/php.ini`, les variables suivantes sont modifiées :

```ini
max_input_vars = 25000
post_max_size = 2G
upload_max_filesize = 2G
```

- Les deux fichiers sont remis sous les noms `remise/scripts/html/cli_php.ini` et `remise/scripts/html/apache_php.ini`. Le script les copie vers `/etc/php/8.4/cli/php.ini` et `/etc/php/8.4/apache2/php.ini` ; s'ils sont absents (première installation), il fait les modifications avec `sed -i`.

- ✅ Vérification :

```sh
$ podman exec moodle grep -E '^(max_input_vars|post_max_size|upload_max_filesize)' /etc/php/8.4/cli/php.ini /etc/php/8.4/apache2/php.ini
/etc/php/8.4/cli/php.ini:max_input_vars = 25000
/etc/php/8.4/cli/php.ini:post_max_size = 2G
/etc/php/8.4/cli/php.ini:upload_max_filesize = 2G
/etc/php/8.4/apache2/php.ini:max_input_vars = 25000
/etc/php/8.4/apache2/php.ini:post_max_size = 2G
/etc/php/8.4/apache2/php.ini:upload_max_filesize = 2G
```

### E) Installation de moodle 5.3

- Le fichier `config.php` (remis dans `remise/scripts/html/config.php`) contient la configuration demandée : `dbtype = 'mysqli'`, `dbhost = 'bd'`, `dbname = 'moodle'`, `dbuser = 'moodle'`, `dbpass = 'INF1070moodle'`, `prefix = 'mdl_'`, `wwwroot = 'http://localhost:8080'` et `dataroot = '/var/www/html/moodledata'`. Le nom `bd` est résolu par le réseau `lmsnet` vers le conteneur `bd`.
- Commandes (dans le script) :

```sh
mkdir -p /var/www/html/moodledata
chown -R www-data:www-data /var/www/html/moodledata /var/www/html/moodle
cp /var/www/html/config.php /var/www/html/moodle/config.php
cd /var/www/html/moodle
sudo -u www-data php admin/cli/install_database.php --adminpass=MoodleInf1070 \
    --adminemail="admin@example.com" --agree-license \
    --fullname="TP4 INF1070 A2026" --shortname="Tp4lms"
```

- `mkdir -p` crée le dossier des données de Moodle ; `chown -R www-data:www-data` en donne la propriété à `www-data`, l'utilisateur d'Apache, qui doit pouvoir y lire et écrire.
- `sudo -u www-data php admin/cli/install_database.php` installe la base de données de Moodle en ligne de commande, en tant que `www-data` :
    - `--adminpass` : mot de passe du compte `admin` ;
    - `--adminemail` : courriel de l'administrateur ;
    - `--agree-license` : accepte la licence sans question ;
    - `--fullname` et `--shortname` : nom complet et nom abrégé du site.
- Extrait de la sortie :

```sh
== Setting up database ==
-->System
 ++ install.xml: Success (33.22 seconds) ++
++ xmldb_main_install: Success (16.14 seconds) ++
...
-->aiprovider_ollama
++ Success (0.15 seconds) ++
...
Installation completed successfully.
```

### F) Connexion sur moodle et Installation de la langue `français (Canada)`

- Connexion à `http://localhost:8080` avec le compte `admin` (mot de passe `MoodleInf1070`).
- Installation de la langue : **Administration du site → Langue → Paquets de langue**, sélection de **Français (Canada) (fr_ca)**, puis **Installer le paquet de langue** (Moodle installe aussi `fr`, dont `fr_ca` dépend), puis **Mettre à jour tous les paquets de langue installés**.
- Langue par défaut : **Administration du site → Langue → Réglages langue**, **Langue par défaut** = `Français (Canada) (fr_ca)`.
- Le réglage **Détection automatique de la langue** (`autolang`) était activé : Moodle utilisait alors la langue du navigateur (`fr`) au lieu de la langue par défaut. Il a été désactivé. Ces réglages peuvent aussi être faits en ligne de commande :

```sh
$ podman exec moodle ls /var/www/html/moodledata/lang
fr
fr_ca
$ podman exec -u www-data moodle php /var/www/html/moodle/admin/cli/cfg.php --name=lang --set=fr_ca
$ podman exec -u www-data moodle php /var/www/html/moodle/admin/cli/cfg.php --name=autolang --set=0
$ podman exec -u www-data moodle php /var/www/html/moodle/admin/cli/purge_caches.php
$ podman exec -u www-data moodle php /var/www/html/moodle/admin/cli/cfg.php --name=lang
fr_ca
$ podman exec -u www-data moodle php /var/www/html/moodle/admin/cli/cfg.php --name=autolang
0
```

- `cfg.php --name=… --set=…` modifie un réglage de Moodle ; sans `--set`, il affiche sa valeur.
- `purge_caches.php` vide les caches de Moodle pour que les changements s'appliquent immédiatement.
- 📷 Page d'accueil (connexion) après déconnexion, en français canadien : voir `images/4F_moodle_fr_ca.png`.


## 5. Installation de moodle ollama

- Tout est automatisé dans `remise/scripts/ollama/install_ollama.sh`, monté sur `/opt` dans le conteneur `ollama` :

```sh
$ podman exec ollama bash /opt/install_ollama.sh
```

- Étapes du script :
    1. `apt-get update` et `apt-get upgrade -y` : met à jour les paquets.
    2. `apt-get install -y zstd` : installe `zstd`, nécessaire pour décompresser l'archive d'Ollama.
    3. `curl -fsSL https://ollama.com/install.sh | sh` : télécharge le script officiel d'installation (`-f` : échoue sur une erreur HTTP, `-s` : silencieux, `-S` : affiche quand même les erreurs, `-L` : suit les redirections) ; le tube `|` envoie ce script sur l'entrée standard de `sh`, qui l'exécute.
    4. Copie de `/opt/ollama.service` vers `/etc/systemd/system/ollama.service`, puis `systemctl daemon-reload`, `systemctl enable ollama` et `systemctl restart ollama` (voir la section 6).
    5. Une boucle attend que `ollama list` réponde.
    6. `ollama pull llama3.2` : télécharge le modèle `llama3.2` (environ 2 Go).
- Le conteneur n'a pas de carte graphique : Ollama fonctionne en mode processeur seulement (CPU), ce qui est plus lent mais suffisant.

- ✅ Vérification :

```sh
$ podman exec ollama ollama list
NAME               ID              SIZE      MODIFIED
llama3.2:latest    a80c4f17acd5    2.0 GB    About a minute ago
$ podman exec ollama systemctl status ollama --no-pager | head -5
● ollama.service - Ollama Service
     Loaded: loaded (/etc/systemd/system/ollama.service; enabled; preset: enabled)
     Active: active (running) since Sat 2026-12-12 10:32:26 EST; 7min ago
 Invocation: 314601940db74dc9b830af14ea681be7
   Main PID: 362 (ollama)
```

## 6. Configuration de ollama pour permettre une connexion d'un autre serveur

- Par défaut, Ollama n'écoute que sur `127.0.0.1` : seul son propre conteneur peut l'utiliser. Pour que le conteneur `moodle` puisse s'y connecter, la ligne suivante est ajoutée dans la section `[Service]` du fichier `/etc/systemd/system/ollama.service` :

```ini
Environment="OLLAMA_HOST=0.0.0.0:11434"
```

- `0.0.0.0` : Ollama écoute sur toutes les interfaces réseau du conteneur ; `11434` : port de l'API d'Ollama.
- Le fichier complet est remis dans `remise/scripts/ollama/ollama.service`. Le script `install_ollama.sh` le copie de `/opt/ollama.service` vers `/etc/systemd/system/ollama.service`, puis :

```sh
systemctl daemon-reload
systemctl restart ollama
```

- `systemctl daemon-reload` : fait relire à systemd les fichiers de service modifiés.
- `systemctl restart ollama` : redémarre Ollama avec la nouvelle configuration.

- ✅ Vérification de la variable :

```sh
$ podman exec ollama systemctl show ollama -p Environment
Environment=PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin OLLAMA_HOST=0.0.0.0:11434
```

- 📷 Depuis la machine hôte, `http://localhost:11434` affiche `Ollama is running` : voir `images/6_ollama_web.png`.
- Test de l'agent d'IA dans le terminal :

```sh
$ podman exec -it ollama ollama run llama3.2
>>> Génère une question à choix multiple (4 choix, avec la bonne réponse) sur les liens symboliques sous Linux, pour le cours INF1070.
```

- `podman exec -it` : exécute une commande dans le conteneur en mode interactif (`-i`) avec un terminal (`-t`) ; `ollama run llama3.2` démarre une conversation avec le modèle. On quitte avec `/bye`.
- 📷 Question et réponse générée : voir `images/6_ollama_question.png`.
- Le modèle a généré une question correcte (bonne réponse C : un lien symbolique est une référence vers un fichier ou un répertoire existant). Son explication contient toutefois une contradiction : elle dit qu'un lien symbolique peut servir à « créer des copies de sécurité », puis rejette ce même choix (B). De plus, `chmod` appliqué à un lien symbolique modifie bien les permissions de sa **cible** (choix D). Les réponses d'un modèle d'IA doivent donc toujours être vérifiées.

## 7. Intégrer le fournisseur d'intelligence artificielle ollama à Moodle 5.3

- Connecté comme `admin`, page **Administration du site → Général → IA → Fournisseurs IA** (`http://localhost:8080/admin/settings.php?section=aiprovider`).
- **Créer une instance de fournisseur** :
  - Plugin : **Fournisseur API Ollama** ;
  - Nom de l'instance : `Ollama TP4` ;
  - Point de terminaison API : `http://ollama:11434`.
    - `ollama` est le nom du conteneur : grâce au DNS du réseau `lmsnet`, le conteneur `moodle` le résout en `10.91.0.4`.
    - `11434` est le port qu'Ollama écoute sur toutes les interfaces (section 6).
- L'instance est ensuite **activée** dans la liste des fournisseurs.
- 📷 Instance créée, avec ses 3 actions activées (Générer texte, Résumer texte, Expliquer texte) : voir `images/7_moodle_ollama_instance.png`.
- **Choix du modèle** : pour chaque action, lien **Paramètres** :
  - Modèle : **Personnalisé** ;
  - Nom de modèle personnalisé : `llama3.2`, c'est-à-dire le modèle téléchargé à la section 5 (`ollama pull llama3.2`) ;
  - **Enregistrer les changements**.
- 📷 Réglages des actions :
  - Générer texte : `images/7_moodle_ollama_modele.png` ;
  - Résumer texte : `images/7_moodle_ollama_modele_resumer.png` ;
  - Expliquer texte : `images/7_moodle_ollama_modele_expliquer.png`.

## 8. Ajuster la sécurité Moodle pour autoriser les communications

- Par défaut, Moodle bloque les requêtes cURL vers les réseaux privés et vers les ports autres que 80 et 443. Deux raisons empêchent donc Moodle de joindre `http://ollama:11434` :
  - l'adresse d'Ollama, `10.91.0.4`, fait partie de la plage bloquée `10.0.0.0/8` ;
  - le port `11434` n'est pas dans la liste des ports autorisés.
- Page **Administration du site → Sécurité → Sécurité HTTP** (`http://localhost:8080/admin/settings.php?section=httpsecurity`) :
  - **Liste d'hôtes bloqués pour cURL** (`curlsecurityblockedhosts`) : la ligne `10.0.0.0/8` est supprimée, sans laisser de ligne vide (Moodle refuse les lignes vides) ;
  - **Liste de ports cURL autorisés** (`curlsecurityallowedport`) : la ligne `11434` est ajoutée ;
  - **Enregistrer les modifications**.
- 📷 Captures des sections modifiées :
  - hôtes bloqués : `images/8_securite_hotes.png` ;
  - ports autorisés : `images/8_securite_ports.png` ;
  - les deux champs ensemble : `images/8_securite_http.png`.
- ✅ Vérification en ligne de commande depuis l'hôte :

```sh
$ podman exec moodle php /var/www/html/moodle/admin/cli/cfg.php --name=curlsecurityblockedhosts
127.0.0.0/8
192.168.0.0/16
172.16.0.0/12
0.0.0.0
localhost
169.254.169.254
0000::1
$ podman exec moodle php /var/www/html/moodle/admin/cli/cfg.php --name=curlsecurityallowedport
443
80
11434
```

- `admin/cli/cfg.php --name=...` affiche la valeur d'un réglage de Moodle enregistré dans la base de données.
- Seule la plage `10.0.0.0/8` est débloquée. Les autres protections restent en place, par exemple `127.0.0.0/8` et `169.254.169.254`.

## 9. Générer du text avec un model IA de Ollama

- Création du cours : **Administration du site → Cours → Ajouter un cours** (`http://localhost:8080/course/edit.php?category=1`) :
  - Nom complet : `INF1070 - Administration Linux` ;
  - Nom abrégé : `INF1070`.
- Dans l'éditeur du **Résumé du cours** (TinyMCE) : menu **Insérer → Générer du texte avec IA**.
  - Au premier usage, Moodle demande d'accepter sa politique d'utilisation de l'IA.
- Prompt utilisé :

```text
Écris une courte description en français pour un cours universitaire d'introduction à l'administration du système Linux (ligne de commande, fichiers, permissions, processus, scripts shell).
```

- Le bouton **Générer** envoie le prompt à Moodle. Moodle le transmet au fournisseur `Ollama TP4` (`http://ollama:11434`, modèle `llama3.2`), qui renvoie le texte.
  - Le texte apparaît après quelques dizaines de secondes, car le modèle tourne sur le processeur de la VM, sans GPU.
- Texte généré (début) :

```text
Cours d'introduction à l'administration du système Linux

Ce cours présente les fondements de l'administration du système Linux, abordant les concepts clés qui permettent de gérer efficacement l'environnement d'exploitation. Les sujets abordés incluent :

- L'utilisation de la ligne de commande : apprendre à naviguer et à manipuler les commandes pour effectuer des tâches de base et plus complexes.
- Les fichiers et les permissions : comprendre les principes de sécurité et d'accès aux fichiers et directories.
- Les processus et la gestion de la mémoire : apprendre à gérer les processus en cours d'exécution et à optimiser les performances.
- Les scripts shell : apprendre à écrire des scripts pour automatiser des tâches répétitives ...
```

- Le texte est ensuite inséré avec **Insérer**, puis le cours est enregistré avec **Enregistrer et afficher**.
- 📷 Voir `images/9_description_ia.png`.
- Analyse : la description reprend bien les sujets demandés, mais il faut la relire avant de la publier.
  - Elle contient un anglicisme : « directories » au lieu de « répertoires ».
  - Elle ajoute « la gestion de la mémoire », qui n'était pas demandée.

## 10. Générer un resumé avec l'agent IA Ollama

- Une ressource **Page** est ajoutée au cours INF1070, dans la section Généralités :
  - mode d'édition activé, puis **+ → Activité ou ressource → Page** ;
  - Nom : `Les permissions sous Linux`.
- Contenu de la page :

```text
Sous Linux, chaque fichier possède un propriétaire, un groupe et des permissions. Les permissions sont divisées en trois catégories : le propriétaire (u), le groupe (g) et les autres (o). Pour chaque catégorie, on peut accorder la lecture (r), l'écriture (w) et l'exécution (x). La commande ls -l affiche ces permissions sous la forme -rwxr-xr--. La commande chmod modifie les permissions, en notation symbolique (chmod u+x script.sh) ou octale (chmod 754 script.sh), où 4 vaut la lecture, 2 l'écriture et 1 l'exécution. La commande chown change le propriétaire et le groupe d'un fichier. Pour un répertoire, la permission x permet d'y entrer avec cd, et r permet d'en lister le contenu. Enfin, umask définit les permissions retirées par défaut lors de la création d'un fichier.
```

- Sur la page affichée (`http://localhost:8080/mod/page/view.php?id=2`), le bouton **✨ Fonctionnalités IA → Résumer** utilise le placement « Assistance au cours » de Moodle.
  - Moodle envoie le texte de la page à Ollama avec l'instruction système de l'action **Résumer texte** (modèle `llama3.2`, section 7).
  - Le résumé s'affiche dans le panneau **Résumé IA**, à droite.
- Résumé généré :

```text
Voici un résumé du texte :

Le système de fichiers sous Linux permet de gérer les permissions de fichiers et de répertoires. Il y a trois catégories de permissions : le propriétaire (u), le groupe (g) et les autres (o).

Chaque catégorie a 3 permissions : lecture (r), écriture (w) et exécution (x).

La commande `ls -l` affiche les permissions sous la forme -rwxr-xr--, tandis que `chmod` permet de les modifier.

Il existe deux formes de notation : symbolique (chmod u+x script.sh) et octale (chmod 754 script.sh).

`chown` permet de changer le propriétaire et le groupe d'un fichier.

Pour un répertoire, la permission `x` permet d'y entrer et `r` permet de lister son contenu.

Enfin, `umask` définit les permissions retirées par défaut lors de la création d'un fichier.
```

- 📷 Voir `images/10_resume_ia.png`.
- Analyse : le résumé est fidèle et reprend toutes les idées principales, mais il a 2 défauts :
  - il oublie la valeur des chiffres octaux (4 = lecture, 2 = écriture, 1 = exécution) ;
  - il garde des accents graves de formatage markdown (`` `chmod` ``), alors que l'instruction système de Moodle demande du texte brut.
- Comme pour la section 9, le texte produit par l'IA doit être relu par l'enseignant avant d'être publié aux étudiants.

---

## Persistance des données

- Les dossiers de `remise/` sont montés dans les conteneurs avec `--mount type=bind` (section 2). Ce que les conteneurs y écrivent reste donc sur l'hôte, même si les conteneurs sont supprimés :
  - `remise/mysql` → `/var/lib/mysql` (bd) : fichiers de la base de données MySQL ;
  - `remise/html` → `/var/www/html` (moodle) : code de Moodle (`moodle/`) et ses données (`moodledata/`) ;
  - `remise/scripts/moodle/apache2` → `/etc/apache2` (moodle) : configuration d'Apache, remplie par l'installation du paquet `apache2` ;
  - `remise/scripts/moodle/php` → `/etc/php` (moodle) : configuration de PHP 8.4 (`8.4/cli/php.ini`, `8.4/apache2/php.ini`) ;
  - `remise/scripts/bd`, `remise/scripts/moodle` et `remise/scripts/ollama` → `/opt` : scripts d'installation et fichiers de configuration.
- La taille des dossiers sur l'hôte montre qu'ils contiennent bien les données écrites par les conteneurs :

```sh
$ du -sh html/* scripts/moodle/apache2 scripts/moodle/php
4,0K	html/000-default.conf
4,0K	html/config.php
12K	html/index.html
630M	html/moodle
40M	html/moodledata
696K	scripts/moodle/apache2
320K	scripts/moodle/php
$ podman unshare du -sh mysql
250M	mysql
```

- `podman unshare` exécute `du` dans l'espace de noms des utilisateurs de Podman. Les fichiers de `mysql` appartiennent à l'utilisateur `mysql` du conteneur : sans `podman unshare`, l'utilisateur de l'hôte ne peut pas les lire.
- Dans l'archive remise, seul le code source de Moodle (`html/moodle`, 630 Mo) est exclu, à cause de sa taille. Il est retéléchargé automatiquement par `install_moodle.sh`, à partir de l'archive officielle v5.3.1. Tous les autres dossiers montés sont remis avec leur contenu : `mysql`, `html/moodledata`, `scripts/moodle/apache2` et `scripts/moodle/php`.

---

## Les images

Toutes les captures sont dans le sous-dossier `remise/images`.

### 4A) Page par défaut d'Apache (http://localhost:8080)

![Page Apache](images/4A_apache.png)

### 4F) Moodle en français (Canada)

![Moodle fr_ca](images/4F_moodle_fr_ca.png)

### 6) Ollama accessible depuis l'hôte (http://localhost:11434)

![Ollama is running](images/6_ollama_web.png)

### 6) Question générée par llama3.2 dans le terminal

![Question Ollama](images/6_ollama_question.png)

### 7) Instance du fournisseur Ollama dans Moodle

![Instance Ollama](images/7_moodle_ollama_instance.png)

### 7) Modèle llama3.2 : action Générer texte

![Modèle générer](images/7_moodle_ollama_modele.png)

### 7) Modèle llama3.2 : action Résumer texte

![Modèle résumer](images/7_moodle_ollama_modele_resumer.png)

### 7) Modèle llama3.2 : action Expliquer texte

![Modèle expliquer](images/7_moodle_ollama_modele_expliquer.png)

### 8) Sécurité HTTP : hôtes bloqués et ports autorisés pour cURL

![Sécurité HTTP](images/8_securite_http.png)

### 8) Hôtes bloqués pour cURL (10.0.0.0/8 retiré)

![Hôtes bloqués](images/8_securite_hotes.png)

### 8) Ports cURL autorisés (11434 ajouté)

![Ports autorisés](images/8_securite_ports.png)

### 9) Description du cours générée par l'IA

![Description IA](images/9_description_ia.png)

### 10) Résumé de la Page généré par l'IA

![Résumé IA](images/10_resume_ia.png)
