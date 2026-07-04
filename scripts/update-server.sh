#!/bin/bash
echo "Mise à jour du serveur distant via SSH..."
scp target/app.jar user@serveur:/opt/apps/
echo "Déploiement distant terminé."
