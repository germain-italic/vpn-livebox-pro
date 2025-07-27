#!/bin/bash

# Script de test pour valider la solution 2 (redémarrage xl2tpd + attente robuste)
echo "🧪 Test de la solution 2 - Connexion VPN robuste"

PROJECT_ROOT="/home/vagrant/vpn-livebox-pro-7"
cd "$PROJECT_ROOT"

# Charger les variables d'environnement
source tests/vm-load-env.sh
load_vm_env

echo "🌐 IP publique avant: $(curl -s --connect-timeout 5 ifconfig.me || echo 'TIMEOUT')"

echo "🧹 Nettoyage initial..."
sudo bash src/disconnect-livebox.sh

echo "🚀 Test connexion VPN avec solution 2..."
if timeout 300 sudo bash src/connect-livebox.sh; then
    echo "✅ Script de connexion terminé avec succès"
    
    echo "🔍 Vérification finale:"
    echo "- Interface ppp0:"
    ip addr show ppp0 2>/dev/null | grep -E "inet|link" || echo "  Absent"
    
    echo "- Routes ppp0:"
    ip route show | grep ppp0 || echo "  Aucune"
    
    echo "- IP publique finale:"
    final_ip=$(curl -s --connect-timeout 10 ifconfig.me || echo 'TIMEOUT')
    echo "  $final_ip"
    
    if [ "$final_ip" == "$LIVEBOX_IP" ]; then
        echo "🎉 SUCCESS: VPN fonctionne parfaitement!"
    elif [ "$final_ip" == "TIMEOUT" ]; then
        echo "⚠️  Connectivité internet limitée"
    else
        echo "⚠️  VPN connecté mais routage incorrect (IP: $final_ip)"
    fi
else
    echo "❌ Échec du script de connexion"
    echo "🔍 État après échec:"
    echo "- IPsec: $(sudo ipsec status | wc -l) tunnels"
    echo "- xl2tpd: $(systemctl is-active xl2tpd)"
    echo "- pppd: $(pgrep -c pppd || echo '0') processus"
fi