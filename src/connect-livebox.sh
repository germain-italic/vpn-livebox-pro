#!/bin/bash

set -e

# Charger les variables d'environnement
source ./src/load-env.sh
load_env
validate_env

# Déployer les configurations depuis les templates
echo "🔧 Déploiement des configurations..."
./scripts/deploy-config.sh

echo "🧹 Nettoyage préalable..."
./src/disconnect-livebox.sh

echo "➡️  Démarrage du tunnel IPsec..."
sudo ipsec up livebox

echo "⏳ Pause pour l'établissement..."
sleep 2

# Fonction robuste pour créer l'interface ppp0
create_ppp0_interface() {
    local max_attempts=3
    local max_wait_per_attempt=60
    
    for attempt in $(seq 1 $max_attempts); do
        echo "➡️  Initialisation du tunnel L2TP (tentative $attempt/$max_attempts)..."
        
        # Redémarrer xl2tpd pour s'assurer qu'il est dans un état propre
        echo "🔄 Redémarrage xl2tpd pour initialisation propre..."
        sudo systemctl restart xl2tpd
        sleep 3
        
        # Vérifier que xl2tpd est actif
        if ! systemctl is-active xl2tpd >/dev/null 2>&1; then
            echo "⚠️  xl2tpd n'est pas actif, tentative suivante..."
            continue
        fi
        
        # Lancer la connexion L2TP
        echo "📞 Lancement connexion L2TP vers Livebox..."
        echo "c livebox" | sudo tee /var/run/xl2tpd/l2tp-control >/dev/null
        
        echo "⏳ Attente de l'interface ppp0 (${max_wait_per_attempt}s max)..."
        
        # Attente robuste avec diagnostics intermédiaires
        for i in $(seq 1 $max_wait_per_attempt); do
            if ip addr show ppp0 &>/dev/null 2>&1; then
                echo "✅ Interface ppp0 créée après ${i}s (tentative $attempt)"
                
                # Attendre un peu que l'interface soit complètement configurée
                sleep 2
                
                # Vérifier que l'interface est bien configurée
                if ip route show | grep "dev ppp0" >/dev/null 2>&1; then
                    echo "✅ Interface ppp0 complètement configurée"
                    return 0
                else
                    echo "⚠️  Interface ppp0 créée mais pas de routes - attente..."
                    sleep 3
                    if ip route show | grep "dev ppp0" >/dev/null 2>&1; then
                        echo "✅ Routes ppp0 maintenant disponibles"
                        return 0
                    fi
                fi
            fi
            
            # Diagnostics intermédiaires
            if [ $((i % 15)) -eq 0 ]; then
                echo "⏳ Attente ppp0... ${i}s/${max_wait_per_attempt}s (tentative $attempt)"
                local pppd_count=$(pgrep -c pppd 2>/dev/null || echo "0")
                echo "   📊 Processus pppd actifs: $pppd_count"
                
                # Si aucun pppd après 30s, il y a un problème
                if [ $i -eq 30 ] && [ "$pppd_count" -eq "0" ]; then
                    echo "⚠️  Aucun processus pppd après 30s - problème probable"
                    break
                fi
            fi
            
            sleep 1
        done
        
        echo "❌ Tentative $attempt échouée - interface ppp0 non créée après ${max_wait_per_attempt}s"
        
        # Diagnostic de la tentative échouée
        echo "🔍 Diagnostic tentative $attempt:"
        echo "   - xl2tpd actif: $(systemctl is-active xl2tpd 2>/dev/null || echo 'inconnu')"
        echo "   - Processus pppd: $(pgrep -c pppd 2>/dev/null || echo '0')"
        
        # Nettoyer avant la tentative suivante
        if [ $attempt -lt $max_attempts ]; then
            echo "🧹 Nettoyage avant tentative suivante..."
            pkill -f pppd 2>/dev/null || true
            sleep 2
        fi
    done
    
    # Toutes les tentatives ont échoué
    echo "❌ Échec création ppp0 après $max_attempts tentatives"
    echo "🔍 Diagnostic final:"
    echo "   - État xl2tpd: $(systemctl is-active xl2tpd 2>/dev/null || echo 'inconnu')"
    echo "   - Processus pppd: $(pgrep -f pppd 2>/dev/null || echo 'aucun')"
    echo "   - Logs xl2tpd récents:"
    sudo journalctl -u xl2tpd --no-pager -n 5 2>/dev/null | tail -3 | sed 's/^/     /'
    
    return 1
}

# Appeler la fonction de création ppp0
if ! create_ppp0_interface; then
    echo "❌ Échec de création de l'interface ppp0 - arrêt du script"
    exit 1
fi

echo "🔍 Vérification de la connexion..."
./src/check-livebox.sh

# Configuration automatique du routage VPN en environnement VM
configure_vm_routing() {
    # Détecter si on est dans la VM Vagrant
    if [[ -f "/home/vagrant/.profile" ]] && [[ "$USER" == "vagrant" || "$USER" == "root" ]]; then
        echo "🔧 Détection VM Vagrant - Configuration automatique du routage VPN..."
        
        # Vérifier que ppp0 est disponible
        if ip addr show ppp0 &>/dev/null 2>&1; then
            # Obtenir l'IP du peer VPN
            peer_ip=$(ip route show | grep "dev ppp0 proto kernel" | awk '{print $1}' | head -1)
            if [[ -n "$peer_ip" ]]; then
                echo "📍 Configuration routage via peer: $peer_ip"
                
                # Variables VM depuis .env
                VM_GATEWAY="${VM_GATEWAY}"
                VM_INTERFACE="${VM_INTERFACE}"
                
                # Supprimer route par défaut existante
                ip route del default 2>/dev/null || true
                
                # Ajouter route vers Livebox via interface locale (maintien IPsec)
                ip route add ${LIVEBOX_IP}/32 via ${VM_GATEWAY} dev ${VM_INTERFACE} 2>/dev/null || true
                
                # Route par défaut via VPN
                ip route add default via "$peer_ip" dev ppp0 metric 100
                
                echo "✅ Routage VPN configuré automatiquement pour la VM"
            else
                echo "⚠️  Impossible de trouver l'IP du peer VPN"
            fi
        else
            echo "⚠️  Interface ppp0 non disponible pour le routage"
        fi
    fi
}

# Configuration automatique du routage en VM
configure_vm_routing