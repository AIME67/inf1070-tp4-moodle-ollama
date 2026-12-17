#!/bin/bash
# Installe Ollama et le modèle llama3.2 dans le conteneur ollama.
# À exécuter dans le conteneur ollama, en tant que root.

export DEBIAN_FRONTEND=noninteractive

# mettre a jour les paquets deja installés
apt-get update -q
apt-get upgrade -y -q

#installer zstd
apt-get install -y -q zstd

#installer ollama
curl -fsSL https://ollama.com/install.sh | sh

# Configurer ollama pour accepter les connexions des autres serveurs
cp /opt/ollama.service /etc/systemd/system/ollama.service

#Demarrer le service
systemctl daemon-reload
systemctl enable ollama
systemctl restart ollama

# Attendre que le service réponde
until ollama list > /dev/null 2>&1; do
    sleep 1
done

# Mettre a jour le modele llama3.2
ollama pull llama3.2
