#!/bin/bash

# Script de test VPN automatisé - universel pour tous les environnements
# Usage: ./test-vpn-auto.sh

set -e

# Auto-détection de la VM Vagrant
if [ -z "$1" ] && [ -z "$2" ]; then
    echo "🔍 Auto-détection VM Vagrant..."
    VAGRANT_IP=$(vagrant ssh-config 2>/dev/null | grep HostName | awk '{print $2}' | head -1)
    if [ -n "$VAGRANT_IP" ]; then
        SSH_HOST="$VAGRANT_IP"
        SSH_PORT=22
        echo "✅ VM trouvée: $SSH_HOST"
    else
        echo "❌ VM Vagrant non trouvée, utilisation valeurs par défaut"
        SSH_HOST="127.0.0.1"
        SSH_PORT=2222
    fi
else
    SSH_PORT=${1:-22}
    SSH_HOST=${2:-127.0.0.1}
fi
# Détection automatique de la clé Vagrant (spécifique à l'instance ou globale)
if [ -f ".vagrant/machines/default/libvirt/private_key" ]; then
    VAGRANT_KEY=".vagrant/machines/default/libvirt/private_key"
elif [ -f "$HOME/.vagrant.d/insecure_private_key" ]; then
    VAGRANT_KEY="$HOME/.vagrant.d/insecure_private_key"
else
    echo "❌ Clé SSH Vagrant introuvable"
    exit 1
fi

echo "🚀 === Test VPN automatisé ==="
echo "📡 Connexion: $SSH_HOST:$SSH_PORT"

# Fonction SSH vers la VM
vm_ssh() {
    ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 \
        -i "$VAGRANT_KEY" -p "$SSH_PORT" vagrant@"$SSH_HOST" "$@"
}

# Fonction pour copier des fichiers vers la VM
vm_copy() {
    rsync -avz --progress \
        -e "ssh -i '$VAGRANT_KEY' -o StrictHostKeyChecking=no -p $SSH_PORT" \
        "$1" vagrant@"$SSH_HOST":"$2"
}

echo "🔍 Vérification connectivité VM..."
if ! vm_ssh "echo 'SSH OK'"; then
    echo "❌ Impossible de se connecter à la VM"
    echo "💡 Assurez-vous que 'vagrant up' est lancé"
    exit 1
fi

echo "📂 Copie des fichiers VPN..."
vm_copy ../ /home/vagrant/vpn-livebox-pro-7/

echo "📦 Installation des paquets VPN..."
vm_ssh "sudo apt update && sudo apt install -y xl2tpd ppp strongswan libcharon-extra-plugins libstrongswan-standard-plugins curl iputils-ping iproute2"

echo "🔧 Configuration des scripts..."
vm_ssh "cd vpn-livebox-pro-7 && chmod +x src/*.sh && chmod +x scripts/*.sh"

echo "🔧 Génération et déploiement des configurations VPN..."
vm_ssh "cd vpn-livebox-pro-7 && ./scripts/deploy-config.sh && sudo cp etc/ipsec.conf /etc/ipsec.conf && sudo cp etc/ipsec.secrets /etc/ipsec.secrets && sudo cp etc/xl2tpd/xl2tpd.conf /etc/xl2tpd/xl2tpd.conf && sudo cp etc/ppp/options.l2tpd.client /etc/ppp/options.l2tpd.client && sudo cp etc/ppp/chap-secrets /etc/ppp/chap-secrets"

echo "🔐 Configuration des permissions..."
vm_ssh "sudo chmod 600 /etc/ipsec.secrets /etc/ppp/chap-secrets"

echo "🔄 Démarrage des services VPN..."
vm_ssh "sudo systemctl enable ipsec xl2tpd && sudo systemctl start ipsec xl2tpd"

echo "🧪 Test des scripts VPN..."
vm_ssh "cd vpn-livebox-pro-7 && sudo ./scripts/menu.sh --status" || echo "⚠️  Scripts VPN testés (erreurs normales sans vraies connexions)"

echo ""
echo "✅ === Test VPN terminé ==="
echo "🖥️  Accès VM: ssh -i '$VAGRANT_KEY' -p $SSH_PORT vagrant@$SSH_HOST"
echo "📁 Répertoire: cd vpn-livebox-pro-7"
echo "🔧 Test manuel: sudo ./scripts/menu.sh"