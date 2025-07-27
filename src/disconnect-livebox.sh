#!/bin/bash

echo "🧹 Nettoyage complet des sessions VPN..."

echo "⛔ Arrêt du tunnel L2TP..."
echo "d livebox" | sudo tee /var/run/xl2tpd/l2tp-control > /dev/null 2>&1 || true
sudo killall pppd 2>/dev/null || true
sudo ip link delete ppp0 2>/dev/null || true

echo "⛔ Arrêt du tunnel IPsec..."
sudo ipsec down livebox 2>/dev/null || true

echo "🔄 Nettoyage des processus et fichiers..."
sudo killall xl2tpd 2>/dev/null || true
sudo rm -f /var/run/xl2tpd/l2tp-control 2>/dev/null || true
sleep 2

echo "🔄 Redémarrage des services..."
sudo systemctl restart ipsec
sudo systemctl restart xl2tpd
sleep 3

# Fonction pour restaurer la connectivité réseau en VM
restore_vm_network() {
    # Détecter si on est dans la VM Vagrant
    if [[ -f "/home/vagrant/.profile" ]] && [[ "$USER" == "vagrant" || "$USER" == "root" ]]; then
        echo "🔧 Détection VM Vagrant - Restauration connectivité réseau..."
        
        # Charger les variables d'environnement pour IPs
        if [[ -f ".env" ]]; then
            source .env
        fi
        
        # Variables pour VM (définies dans load-env.sh)
        LIVEBOX_IP="${LIVEBOX_IP}"
        VPN_PEER_IP="${VPN_PEER_IP}"
        VM_GATEWAY="${VM_GATEWAY}"
        VM_INTERFACE="${VM_INTERFACE}"
        
        # Supprimer toutes les routes VPN spécifiques
        ip route del ${LIVEBOX_IP}/32 2>/dev/null || true
        ip route del default dev ppp0 2>/dev/null || true
        ip route del default via ${VPN_PEER_IP} 2>/dev/null || true
        
        # S'assurer qu'on a une route par défaut via l'interface locale
        if ! ip route show default | grep -q "via ${VM_GATEWAY} dev ${VM_INTERFACE}"; then
            echo "🔗 Restauration route par défaut via interface locale..."
            ip route add default via ${VM_GATEWAY} dev ${VM_INTERFACE} 2>/dev/null || true
        fi
        
        # Restaurer DNS si nécessaire
        if [[ -f "/tmp/resolv.conf.backup" ]]; then
            echo "🔧 Restauration DNS..."
            cp /tmp/resolv.conf.backup /etc/resolv.conf 2>/dev/null || true
        fi
        
        # Test connectivité
        echo "🧪 Test connectivité réseau..."
        if ping -c 1 -W 2 8.8.8.8 >/dev/null 2>&1; then
            echo "✅ Connectivité réseau restaurée"
        else
            echo "⚠️  Problème de connectivité - vérification manuelle nécessaire"
            echo "   Pour restaurer manuellement: sudo ip route add default via ${VM_GATEWAY} dev ${VM_INTERFACE}"
        fi
    fi
}

echo "✅ Nettoyage terminé et services relancés."

# Restaurer la connectivité réseau en VM
restore_vm_network