# INF1070 – TP4 : Moodle 5.3 + IA Ollama dans des conteneurs Podman

Travail pratique 4 du cours **INF1070 – Utilisation et administration des systèmes informatiques** (UQAM, automne 2026).

Auteur : **Aimé Oluwatobi Houngbo**

Le but : déployer une plateforme d'apprentissage **Moodle 5.3** complète, répartie sur **trois conteneurs Podman** reliés par un réseau virtuel. On y intègre ensuite un **modèle d'IA local** (Ollama + `llama3.2`), capable de générer, de résumer et d'expliquer du texte directement dans Moodle.

Tout le déploiement est **automatisé par des scripts Bash** : une seule commande, `./tp4.sh`, reconstruit l'environnement de zéro.

> Le rapport complet (commandes, sorties réelles, explications et analyse) se trouve dans [`remise/inf1070a26tp4_rapport.md`](remise/inf1070a26tp4_rapport.md).

---

## Architecture

```text
                        Machine hôte (Debian 13 + Podman)
   ┌──────────────────────────────────────────────────────────────────┐
   │   réseau virtuel  lmsnet  10.91.0.0/29   (passerelle 10.91.0.1)  │
   │                                                                  │
   │  ┌──────────────┐    ┌───────────────────┐    ┌───────────────┐  │
   │  │      bd      │    │      moodle       │    │    ollama     │  │
   │  │  10.91.0.2   │◄───│    10.91.0.3      │───►│   10.91.0.4   │  │
   │  │  MySQL 8.4   │3306│ Apache + PHP 8.4  │    │ Ollama        │  │
   │  │              │    │ Moodle 5.3.1      │    │ llama3.2      │  │
   │  └──────────────┘    └─────────┬─────────┘    └───────┬───────┘  │
   └────────────────────────────────┼──────────────────────┼──────────┘
                                    │ -p 8080:80           │ -p 11434:11434
                        http://localhost:8080    http://localhost:11434
```

| Conteneur | Adresse | Rôle | Ports publiés |
|---|---|---|---|
| `bd` | 10.91.0.2 | Serveur MySQL 8.4 : base `moodle` | aucun (3306 interne seulement) |
| `moodle` | 10.91.0.3 | Apache 2 + PHP 8.4 + Moodle 5.3.1 | 8080 → 80, 8443 → 443 |
| `ollama` | 10.91.0.4 | Serveur d'IA Ollama, modèle `llama3.2` | 11434 → 11434 |

Les conteneurs se trouvent entre eux par leur **nom** : le DNS du réseau Podman fait que `bd` et `ollama` se résolvent depuis `moodle`.

---

## Technologies et notions utilisées

- **Podman** : `podman build`, `podman network create`, `podman run`, `podman exec`, `podman unshare`.
- **Dockerfile** personnalisé avec **`sed`** : `perso.sed` produit `Dockerfileperso`.
- **systemd** dans les conteneurs : `systemctl enable / restart`, fichiers `.service`, `daemon-reload`.
- **Bash** : `set -euo pipefail`, fonctions, boucles d'attente, chemins relatifs avec `$(dirname "$0")`, scripts idempotents (qu'on peut relancer sans erreur).
- **MySQL** : dépôt officiel d'Oracle, création des comptes et de la base avec un script SQL.
- **Apache / PHP** : `DocumentRoot`, réglages `php.ini` (`max_input_vars`, `post_max_size`, `upload_max_filesize`).
- **Moodle CLI** : `install_database.php`, `isinstalled.php`, `cfg.php`.
- **Réseau** : sous-réseau CIDR `/29`, ports publiés, liaison sur `0.0.0.0`.
- **Sécurité Moodle** : liste d'hôtes bloqués et de ports autorisés pour cURL.
- **Montages `bind`** pour la persistance des données (base, code et données de Moodle).

---

## Structure du dépôt

```text
.
├── dockerfile/
│   ├── Dockerfile          # image de base fournie (Debian + systemd)
│   ├── perso.sed           # 3 substitutions sed (utilisateur, mot de passe, nom)
│   ├── Dockerfileperso     # résultat : sed -f perso.sed Dockerfile > Dockerfileperso
│   └── .bashrc
└── remise/
    ├── inf1070a26tp4_rapport.md   # rapport détaillé du TP
    ├── images/                    # captures d'écran (sections 4 à 10)
    ├── html/                      # monté sur /var/www/html (conteneur moodle)
    └── scripts/
        ├── tp4.sh                 # script global : enchaîne toutes les étapes
        ├── hote/prep_reseau.sh    # image, réseau lmsnet, 3 conteneurs
        ├── bd/
        │   ├── install_mysql.sh   # installe MySQL 8.4 et crée les comptes
        │   └── comptes.sql        # base moodle + utilisateur moodle
        ├── html/                  # 000-default.conf, php.ini (cli/apache), config.php
        ├── moodle/install_moodle.sh   # Apache, PHP 8.4, Moodle 5.3.1
        └── ollama/
            ├── install_ollama.sh  # installe Ollama et télécharge llama3.2
            └── ollama.service     # OLLAMA_HOST=0.0.0.0:11434
```

---

## Les étapes du TP

| # | Étape | Comment |
|---|---|---|
| 1 | Image Podman personnalisée | `sed -f perso.sed Dockerfile > Dockerfileperso`, puis `podman build -t inf1070a26tp4_img` |
| 2 | Réseau et conteneurs | `prep_reseau.sh` : réseau `lmsnet` (10.91.0.0/29) et conteneurs `bd`, `moodle`, `ollama` |
| 3 | MySQL 8.4 dans `bd` | `install_mysql.sh` + `comptes.sql` (utilisateur `moodle` limité au réseau 10.91.0.0/29) |
| 4 | Moodle 5.3 dans `moodle` | `install_moodle.sh` : Apache, PHP 8.4, téléchargement de Moodle v5.3.1, installation en ligne de commande, langue français (Canada) |
| 5 | Ollama dans `ollama` | `install_ollama.sh` : script officiel d'Ollama, puis `ollama pull llama3.2` |
| 6 | Ollama joignable par le réseau | `ollama.service` : `Environment="OLLAMA_HOST=0.0.0.0:11434"` |
| 7 | Fournisseur d'IA dans Moodle | Instance « Fournisseur API Ollama », point de terminaison `http://ollama:11434`, modèle `llama3.2` |
| 8 | Sécurité HTTP de Moodle | Retrait de `10.0.0.0/8` des hôtes bloqués par cURL ; ajout du port `11434` |
| 9 | Génération de texte | Description d'un cours générée par l'IA dans l'éditeur TinyMCE |
| 10 | Résumé par l'IA | Résumé d'une page de cours (« Les permissions sous Linux ») |

Pour les sections 9 et 10, le rapport analyse aussi de façon critique les réponses de l'IA : anglicismes, contenu ajouté, contradictions, formatage non demandé.

---

## Exécution

Prérequis : un hôte Linux avec **Podman**, et un accès Internet pour télécharger les paquets, Moodle et le modèle (environ 2 Go).

```sh
cd remise/scripts
./tp4.sh
```

`tp4.sh` exécute, dans l'ordre :

1. `hote/prep_reseau.sh` : supprime l'ancien environnement s'il existe, puis construit l'image, le réseau et les 3 conteneurs ;
2. `podman exec bd bash /opt/install_mysql.sh` ;
3. copie des fichiers de configuration dans `remise/html`, puis `podman exec moodle bash /opt/install_moodle.sh` ;
4. `podman exec ollama bash /opt/install_ollama.sh`.

Une fonction `attendre` vérifie que systemd est prêt dans chaque conteneur avant d'y lancer un script.

Ensuite :

- Moodle : <http://localhost:8080>, avec le compte `admin` ;
- Ollama : <http://localhost:11434>, qui affiche `Ollama is running`.

> **Note :** `install_mysql.sh` attend le paquet `mysql-apt-config_0.8.40-1_all.deb` dans `remise/scripts/bd/`. Il n'est pas versionné ici ; on le télécharge sur <https://dev.mysql.com/downloads/repo/apt/>.

---

## Captures

| Apache | Moodle (fr_ca) | Ollama |
|---|---|---|
| ![Apache](remise/images/4A_apache.png) | ![Moodle](remise/images/4F_moodle_fr_ca.png) | ![Ollama](remise/images/6_ollama_web.png) |

| Fournisseur Ollama dans Moodle | Résumé généré par l'IA |
|---|---|
| ![Instance](remise/images/7_moodle_ollama_instance.png) | ![Résumé](remise/images/10_resume_ia.png) |

Toutes les captures sont dans [`remise/images/`](remise/images).

---

## Remarques

- Les mots de passe présents dans les scripts (`INF1070pass`, `MoodleInf1070`…) sont des **valeurs de laboratoire** fournies par l'énoncé, pour un environnement local et jetable. Il ne faut jamais les utiliser en production.
- L'identifiant et le mot de passe personnels de l'utilisateur Linux du conteneur ont été remplacés par des valeurs génériques (`aime` / `MotDePasse123`).
- Ne sont pas versionnés : les données d'exécution (base MySQL, `moodledata`, configurations générées d'Apache et de PHP) et le code source de Moodle, retéléchargé automatiquement.
- Ce TP n'avait pas encore été corrigé au moment de la publication.
