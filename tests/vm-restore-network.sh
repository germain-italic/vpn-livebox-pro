#!/bin/bash

# Script de restauration rapide de la connectivité réseau VM
echo "🔧 Restauration connectivité réseau VM Vagrant"

# Charger les variables d'environnement
source ./vm-load-env.sh 2>/dev/null || source tests/vm-load-env.sh 2>/dev/null || true
if type load_vm_env &>/dev/null; then
    load_vm_env
fi

echo "📋 État réseau actuel:"
ip route show | head -5

echo "🧹 Nettoyage routes VPN..."
sudo ip route del ${LIVEBOX_IP}/32 2>/dev/null || true
sudo ip route del default dev ppp0 2>/dev/null || true  
sudo ip route del default via ${VPN_PEER_IP} 2>/dev/null || true

echo "🔗 Restauration route par défaut..."
sudo ip route add default via ${EFFECTIVE_GATEWAY} dev ${EFFECTIVE_INTERFACE} 2>/dev/null || true

echo "🔧 Restauration DNS..."
if [[ -f "/tmp/resolv.conf.backup" ]]; then
    sudo cp /tmp/resolv.conf.backup /etc/resolv.conf
    echo "✅ DNS restauré depuis sauvegarde"
else
    # DNS par défaut si pas de sauvegarde
    sudo tee /etc/resolv.conf > /dev/null << EOF
nameserver ${DNS_PRIMARY}
nameserver ${DNS_SECONDARY}
EOF
    echo "✅ DNS par défaut configuré"
fi

echo "📋 Routes après restauration:"
ip route show | head -3

echo "🧪 Test connectivité:"
if ping -c 1 -W 2 8.8.8.8 >/dev/null 2>&1; then
    echo "✅ Ping OK"
    ip_result=$(curl -s --connect-timeout 5 ifconfig.me 2>/dev/null || echo "TIMEOUT")
    echo "🌐 IP publique: $ip_result"
    
    if [[ "$ip_result" != "TIMEOUT" ]]; then
        echo "🎉 Connectivité complètement restaurée !"
    else
        echo "⚠️  Ping OK mais HTTP timeout"
    fi
else
    echo "❌ Problème de connectivité réseau"
    echo "💡 Essayez: sudo systemctl restart networking"
fi