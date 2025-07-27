#!/bin/bash

# Script de routage VPN spécifique à la VM Vagrant
# ATTENTION: Ne pas utiliser en production - conçu uniquement pour les tests VM
# Usage: ./vm-vpn-routing.sh [enable|disable|status]

set -e

ACTION=${1:-enable}

# Charger les variables d'environnement
source ./vm-load-env.sh 2>/dev/null || source tests/vm-load-env.sh 2>/dev/null || true
if type load_vm_env &>/dev/null; then
    load_vm_env
fi

# Couleurs pour les logs
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Vérifier qu'on est bien dans la VM Vagrant
check_vm_environment() {
    if [[ ! -f "/home/vagrant/.profile" ]] || [[ "$(whoami)" != "root" ]]; then
        log_error "Ce script est uniquement pour la VM Vagrant et nécessite sudo"
        log_error "Usage: sudo ./vm-vpn-routing.sh [enable|disable|status]"
        exit 1
    fi
}

# Attendre que ppp0 soit disponible
wait_for_ppp0() {
    log_info "Attente de l'interface ppp0..."
    for i in {1..30}; do
        if ip link show ppp0 >/dev/null 2>&1; then
            log_info "Interface ppp0 trouvée après ${i}s"
            return 0
        fi
        sleep 1
    done
    log_error "Interface ppp0 non trouvée après 30s"
    return 1
}

# Sauvegarder la configuration réseau actuelle
save_network_config() {
    log_info "Sauvegarde de la configuration réseau..."
    
    # Sauvegarder les routes
    ip route show > /tmp/routes_backup.txt
    
    # Sauvegarder resolv.conf
    cp /etc/resolv.conf /tmp/resolv.conf.backup
    
    log_info "Configuration sauvegardée dans /tmp/"
}

# Configurer le routage VPN pour les tests
enable_vpn_routing() {
    check_vm_environment
    
    if ! ip link show ppp0 >/dev/null 2>&1; then
        log_error "Interface ppp0 non trouvée. Connectez-vous d'abord au VPN."
        exit 1
    fi
    
    save_network_config
    
    log_info "Configuration du routage VPN pour tests..."
    
    # Obtenir les informations réseau  
    PEER_IP=$(ip route show | grep "${VPN_PEER_IP} dev ppp0" | awk '{print $1}' | head -1)
    if [[ -z "$PEER_IP" ]]; then
        PEER_IP="${VPN_PEER_IP}"
    fi
    
    # Utiliser les variables d'environnement pour la gateway locale
    LOCAL_GW="${EFFECTIVE_GATEWAY}"
    LOCAL_DEV="${EFFECTIVE_INTERFACE}"
    
    log_info "Gateway locale: $LOCAL_GW via $LOCAL_DEV"
    log_info "Peer VPN: $PEER_IP"
    
    # 1. Ajouter route spécifique pour garder l'accès à la Livebox via l'interface locale
    if [[ -n "$LOCAL_GW" ]] && [[ -n "$LOCAL_DEV" ]]; then
        # Route vers la Livebox publique via l'interface locale (pour maintenir IPsec)
        ip route add ${LIVEBOX_IP}/32 via $LOCAL_GW dev $LOCAL_DEV 2>/dev/null || true
        log_info "Route de maintien IPsec ajoutée: ${LIVEBOX_IP} via $LOCAL_GW"
    fi
    
    # 2. Configurer DNS pour le VPN
    log_info "Configuration DNS..."
    cat > /etc/resolv.conf << EOF
# Configuration DNS pour tests VPN - VM seulement
nameserver ${DNS_PRIMARY}
nameserver ${DNS_SECONDARY}
EOF
    
    # 3. Supprimer route par défaut existante et ajouter via peer VPN
    log_info "Configuration route par défaut via VPN..."
    ip route del default 2>/dev/null || true
    ip route add default via $PEER_IP dev ppp0 metric 100 2>/dev/null || true
    
    # 4. Test de connectivité
    log_info "Test de connectivité VPN..."
    if timeout 5 ping -c 2 8.8.8.8 >/dev/null 2>&1; then
        log_info "✅ Connectivité VPN fonctionnelle"
        
        # Test de l'IP publique
        PUBLIC_IP=$(timeout 10 curl -s ifconfig.me 2>/dev/null || echo "ERREUR")
        if [[ "$PUBLIC_IP" != "ERREUR" ]]; then
            log_info "✅ IP publique via VPN: $PUBLIC_IP"
        else
            log_warn "⚠️ Impossible de récupérer l'IP publique"
        fi
    else
        log_warn "⚠️ Connectivité VPN limitée"
    fi
    
    log_info "Routage VPN activé. Utilisez './vm-vpn-routing.sh disable' pour restaurer."
}

# Désactiver le routage VPN et restaurer la config
disable_vpn_routing() {
    check_vm_environment
    
    log_info "Restauration de la configuration réseau..."
    
    # Supprimer les routes VPN
    ip route del default metric 50 2>/dev/null || true
    ip route del ${LIVEBOX_IP}/32 2>/dev/null || true
    
    # Restaurer resolv.conf si sauvegardé
    if [[ -f "/tmp/resolv.conf.backup" ]]; then
        cp /tmp/resolv.conf.backup /etc/resolv.conf
        log_info "DNS restauré"
    fi
    
    # S'assurer qu'on a une route par défaut
    if ! ip route show default | grep -q "default"; then
        # Utiliser les variables d'environnement
        LOCAL_GW="${EFFECTIVE_GATEWAY}"
        LOCAL_DEV="${EFFECTIVE_INTERFACE}"
        ip route add default via $LOCAL_GW dev $LOCAL_DEV 2>/dev/null || true
        log_info "Route par défaut restaurée: $LOCAL_GW via $LOCAL_DEV"
    fi
    
    log_info "✅ Configuration réseau restaurée"
}

# Afficher le statut du routage
show_status() {
    echo "=== Statut du routage réseau ==="
    echo
    echo "Interfaces réseau:"
    ip addr show | grep -E "^[0-9]+:|inet "
    echo
    echo "Table de routage:"
    ip route show
    echo
    echo "DNS actuel:"
    cat /etc/resolv.conf | grep -v "^#"
    echo
    if ip link show ppp0 >/dev/null 2>&1; then
        echo "✅ Interface ppp0: ACTIVE"
        if ip route show | grep -q "default.*ppp0"; then
            echo "✅ Routage VPN: ACTIF"
        else
            echo "⚠️ Routage VPN: INACTIF"
        fi
    else
        echo "❌ Interface ppp0: ABSENTE"
    fi
}

# Point d'entrée principal
case "$ACTION" in
    "enable")
        enable_vpn_routing
        ;;
    "disable")
        disable_vpn_routing
        ;;
    "status")
        show_status
        ;;
    *)
        echo "Usage: sudo $0 [enable|disable|status]"
        echo ""
        echo "  enable  - Active le routage VPN (trafic via ppp0)"
        echo "  disable - Désactive le routage VPN (restaure eth0)"
        echo "  status  - Affiche l'état du routage"
        echo ""
        echo "ATTENTION: Script uniquement pour VM Vagrant de test"
        exit 1
        ;;
esac