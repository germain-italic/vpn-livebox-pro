#!/bin/bash

# Menu TUI pour la gestion du VPN Livebox Pro 7
# Usage: ./vpn.sh
# Ce script fait appel aux scripts individuels pour chaque fonction

set -e

# Déterminer le répertoire de base du projet
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Vérifier les privilèges root/sudo
check_privileges() {
    if [ "$EUID" -ne 0 ]; then
        echo "❌ Ce script nécessite des privilèges root pour gérer le VPN"
        echo "💡 Exécutez: sudo $0"
        exit 1
    fi
}

# Fonction pour appeler le script de vérification du statut
show_status() {
    echo ""
    echo "🔍 === STATUT VPN LIVEBOX PRO 7 ==="
    echo ""
    $PROJECT_ROOT/src/check-livebox.sh
    
    echo ""
    echo "📊 État des services:"
    systemctl is-active ipsec >/dev/null && echo "   ✅ IPsec: actif" || echo "   ❌ IPsec: inactif"
    systemctl is-active xl2tpd >/dev/null && echo "   ✅ xl2tpd: actif" || echo "   ❌ xl2tpd: inactif"
    echo ""
}

# Fonction pour appeler le script de configuration
show_config() {
    echo ""
    echo "🔧 === CONFIGURATION VPN ==="
    echo ""
    $PROJECT_ROOT/src/conf-livebox.sh
    echo ""
}

# Fonction pour appeler le script de connexion
connect_vpn() {
    echo ""
    echo "🚀 === CONNEXION VPN ==="
    echo ""
    read -p "Confirmer la connexion VPN ? (o/N): " confirm
    if [[ $confirm =~ ^[Oo]$ ]]; then
        echo "🔄 Lancement de la connexion..."
        $PROJECT_ROOT/src/connect-livebox.sh
    else
        echo "❌ Connexion annulée"
    fi
    echo ""
}

# Fonction pour appeler le script de déconnexion
disconnect_vpn() {
    echo ""
    echo "🛑 === DÉCONNEXION VPN ==="
    echo ""
    read -p "Confirmer la déconnexion VPN ? (o/N): " confirm
    if [[ $confirm =~ ^[Oo]$ ]]; then
        echo "🔄 Lancement de la déconnexion..."
        $PROJECT_ROOT/src/disconnect-livebox.sh
    else
        echo "❌ Déconnexion annulée"
    fi
    echo ""
}

# Fonction pour afficher le statut des services
show_services() {
    echo ""
    echo "📊 === STATUT DES SERVICES ==="
    echo ""
    
    echo "🔐 Service IPsec (strongSwan):"
    systemctl status ipsec --no-pager -l | head -10
    echo ""
    
    echo "🔗 Service xl2tpd:"
    systemctl status xl2tpd --no-pager -l | head -10
    echo ""
    
    echo "📡 Connexions IPsec actives:"
    ipsec statusall | head -15
    echo ""
}

# Fonction pour afficher le menu principal
show_menu() {
    # clear screen if TERM is available, otherwise just add newlines
    if [ -n "$TERM" ] && [ "$TERM" != "dumb" ]; then
        clear
    else
        echo -e "\n\n\n"
    fi
    echo "╔══════════════════════════════════════════════════════════════╗"
    echo "║                      VPN LIVEBOX PRO 7                       ║"
    echo "║                      Gestionnaire TUI                        ║"
    echo "╠══════════════════════════════════════════════════════════════╣"
    echo "║                                                              ║"
    echo "║  1) Verifier le statut                                       ║"
    echo "║  2) Connecter au VPN                                         ║"
    echo "║  3) Deconnecter du VPN                                       ║"
    echo "║  4) Afficher la configuration                                ║"
    echo "║  5) Statut des services systeme                              ║"
    echo "║                                                              ║"
    echo "║  0) Quitter                                                  ║"
    echo "║                                                              ║"
    echo "╚══════════════════════════════════════════════════════════════╝"
    echo ""
}

# Fonction pour pause
pause() {
    echo ""
    read -p "Appuyez sur ENTRÉE pour continuer..."
}

# Point d'entrée principal
main() {
    # Vérifier les privilèges
    check_privileges
    
    # Si arguments passés en ligne de commande
    case "${1:-}" in
        "connect"|"start")
            echo "🚀 Connexion VPN..."
            $PROJECT_ROOT/src/connect-livebox.sh
            exit 0
            ;;
        "disconnect"|"stop")
            echo "🛑 Déconnexion VPN..."
            $PROJECT_ROOT/src/disconnect-livebox.sh
            exit 0
            ;;
        "status"|"check")
            $PROJECT_ROOT/src/check-livebox.sh
            exit 0
            ;;
        "config"|"conf")
            $PROJECT_ROOT/src/conf-livebox.sh
            exit 0
            ;;
        "services")
            show_services
            exit 0
            ;;
        "help"|"-h"|"--help")
            echo "Usage: sudo $0 [connect|disconnect|status|config|services]"
            echo ""
            echo "Sans argument: Lance le menu interactif TUI"
            echo ""
            echo "Arguments disponibles:"
            echo "  connect     - Connecter au VPN"
            echo "  disconnect  - Déconnecter du VPN"  
            echo "  status      - Afficher le statut VPN"
            echo "  config      - Afficher la configuration"
            echo "  services    - Statut des services système"
            echo ""
            echo "Scripts utilisés:"
            echo "  $PROJECT_ROOT/src/connect-livebox.sh    - Script de connexion"
            echo "  $PROJECT_ROOT/src/disconnect-livebox.sh - Script de déconnexion"
            echo "  $PROJECT_ROOT/src/check-livebox.sh      - Script de vérification"
            echo "  $PROJECT_ROOT/src/conf-livebox.sh       - Script de configuration"
            echo ""
            exit 0
            ;;
    esac
    
    # Menu interactif
    while true; do
        show_menu
        
        # Affichage du statut rapide avec IP publique
        echo "Statut actuel:"
        $PROJECT_ROOT/src/check-livebox.sh | head -1
        echo -n "🌍 IP publique: "
        timeout 3 curl -s ifconfig.me 2>/dev/null || echo "❌ Non accessible"
        echo ""
        
        read -p "Votre choix [0-5]: " choice
        
        case $choice in
            1)
                show_status
                pause
                ;;
            2)
                connect_vpn
                pause
                ;;
            3)
                disconnect_vpn
                pause
                ;;
            4)
                show_config
                pause
                ;;
            5)
                show_services
                pause
                ;;
            0)
                echo ""
                echo "👋 Au revoir !"
                echo ""
                exit 0
                ;;
            *)
                echo ""
                echo "❌ Choix invalide. Veuillez sélectionner 0-5."
                sleep 2
                ;;
        esac
    done
}

# Lancer le script principal
main "$@"