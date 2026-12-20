#!/bin/bash

# Script de test complet VPN pour VM Vagrant
# Ce script s'assure que le réseau fonctionne et teste le VPN

PROJECT_ROOT="/home/vagrant/vpn-livebox-pro-7"
cd "$PROJECT_ROOT"

echo "🚀 Test complet VPN - VM Vagrant"

# Charger les variables d'environnement
source tests/vm-load-env.sh
load_vm_env

# IP publique de sortie avant VPN (à définir dans .env)
: "${VPN_SERVER_IP:?VPN_SERVER_IP non défini dans .env}"

# Fonction pour obtenir l'IP publique
get_public_ip() {
    curl -s --connect-timeout 10 ifconfig.me 2>/dev/null || echo "TIMEOUT"
}

# Fonction pour restaurer la connectivité réseau si nécessaire
ensure_network() {
    if ! ping -c 1 8.8.8.8 >/dev/null 2>&1; then
        echo "🔧 Restauration connectivité réseau..."
        ip route add default via ${EFFECTIVE_GATEWAY} dev ${EFFECTIVE_INTERFACE} 2>/dev/null || true
        if ping -c 1 8.8.8.8 >/dev/null 2>&1; then
            echo "✅ Réseau restauré"
        else
            echo "❌ Échec restauration réseau"
            return 1
        fi
    fi
    return 0
}

# Fonction pour tester et corriger le routage VPN
fix_vpn_routing() {
    if ! ip addr show ppp0 >/dev/null 2>&1; then
        echo "❌ Interface ppp0 non disponible"
        return 1
    fi
    
    echo "🔧 Configuration routage VPN..."
    
    # Obtenir le peer IP
    peer_info=$(ip route show | grep "dev ppp0 proto kernel")
    if [ -z "$peer_info" ]; then
        echo "❌ Route ppp0 introuvable"
        return 1
    fi
    
    peer_ip=$(echo "$peer_info" | awk '{print $1}')
    echo "📍 Peer VPN: $peer_ip"
    
    # Supprimer route par défaut existante
    ip route del default 2>/dev/null || true
    
    # Ajouter route spécifique pour la Livebox via l'interface locale
    ip route add ${LIVEBOX_IP}/32 via ${EFFECTIVE_GATEWAY} dev ${EFFECTIVE_INTERFACE} 2>/dev/null || true
    
    # Route par défaut via VPN
    ip route add default via "$peer_ip" dev ppp0 metric 100
    
    echo "📋 Routes finales:"
    ip route show
    
    return 0
}

# Test principal
main() {
    echo "🌐 IP publique initiale: $(get_public_ip)"
    
    # S'assurer que le réseau fonctionne
    if ! ensure_network; then
        echo "❌ Échec: réseau non fonctionnel"
        exit 1
    fi
    
    # Tenter connexion VPN
    echo "🔐 Connexion VPN (timeout 90s)..."
    timeout 90 bash src/connect-livebox.sh
    
    # Attendre un peu que tout se stabilise
    sleep 10
    
    # Vérifier si ppp0 existe
    if ip addr show ppp0 >/dev/null 2>&1; then
        echo "✅ Interface ppp0 créée"
        
        # Configuration du routage
        if fix_vpn_routing; then
            echo "🌐 Test IP publique après VPN..."
            sleep 5
            
            final_ip=$(get_public_ip)
            echo "🌐 IP publique finale: $final_ip"
            
            if [ "$final_ip" != "TIMEOUT" ] && [ "$final_ip" != "${VPN_SERVER_IP}" ]; then
                echo "🎉 SUCCESS: VPN fonctionne ! IP changée vers $final_ip"
                
                # Test de connectivité
                echo "🔍 Test connectivité finale:"
                curl -s --connect-timeout 5 httpbin.org/ip | head -3
                
                return 0
            else
                echo "⚠️  VPN connecté mais IP non changée"
            fi
        else
            echo "❌ Échec configuration routage"
        fi
    else
        echo "❌ Interface ppp0 non créée - problème de connexion VPN"
        
        echo "🔍 Diagnostic:"
        echo "- Service strongswan: $(systemctl is-active strongswan)"
        echo "- Service xl2tpd: $(systemctl is-active xl2tpd)"
        echo "- Tunnels IPsec:"
        ipsec status || echo "  Aucun tunnel"
    fi
    
    echo "❌ Test VPN échoué"
    return 1
}

# Exécuter le test
main "$@"