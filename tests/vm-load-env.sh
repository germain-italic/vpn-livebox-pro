#!/bin/bash

# Fonction utilitaire pour charger les variables d'environnement dans les tests VM
load_vm_env() {
    local project_root="/home/vagrant/vpn-livebox-pro-7"
    
    # Charger le fichier .env s'il existe
    if [[ -f "$project_root/.env" ]]; then
        source "$project_root/.env"
    elif [[ -f ".env" ]]; then
        source .env
    fi
    
    # Vérifier les variables critiques - TOUTES doivent être dans .env
    local missing_vars=()
    [[ -z "$LIVEBOX_IP" ]] && missing_vars+=("LIVEBOX_IP")
    [[ -z "$VPN_PEER_IP" ]] && missing_vars+=("VPN_PEER_IP")
    [[ -z "$VM_GATEWAY" && -z "$LOCAL_GATEWAY" ]] && missing_vars+=("VM_GATEWAY ou LOCAL_GATEWAY")
    [[ -z "$VM_INTERFACE" && -z "$LOCAL_INTERFACE" ]] && missing_vars+=("VM_INTERFACE ou LOCAL_INTERFACE")
    
    if [[ ${#missing_vars[@]} -gt 0 ]]; then
        echo "❌ Variables manquantes dans .env: ${missing_vars[*]}"
        echo "💡 Copiez .env.example vers .env et configurez-le"
        return 1
    fi
    
    # Variables spécifiques à la VM (utilisent VM_* en priorité, sinon LOCAL_*)
    EFFECTIVE_GATEWAY="${VM_GATEWAY:-${LOCAL_GATEWAY}}"
    EFFECTIVE_INTERFACE="${VM_INTERFACE:-${LOCAL_INTERFACE}}"
    EFFECTIVE_NETWORK="${VM_NETWORK:-${LOCAL_NETWORK}}"
    
    # Variables avec fallbacks uniquement si vraiment absentes
    DNS_PRIMARY="${DNS_PRIMARY:-auto}"
    DNS_SECONDARY="${DNS_SECONDARY:-auto}"
    VPN_CLIENT_IP="${VPN_CLIENT_IP:-auto}"
    
    # Export pour utilisation dans les sous-scripts
    export LIVEBOX_IP VPN_PEER_IP VPN_CLIENT_IP
    export EFFECTIVE_GATEWAY EFFECTIVE_INTERFACE EFFECTIVE_NETWORK
    export DNS_PRIMARY DNS_SECONDARY
    export VM_GATEWAY VM_INTERFACE LOCAL_GATEWAY LOCAL_INTERFACE
}

# Fonction pour valider la configuration (appelée après load_vm_env)
validate_vm_config() {
    if [[ -z "$LIVEBOX_IP" || -z "$VPN_PEER_IP" || -z "$EFFECTIVE_GATEWAY" || -z "$EFFECTIVE_INTERFACE" ]]; then
        echo "❌ Configuration VM incomplète"
        echo "💡 Vérifiez votre fichier .env"
        return 1
    fi
    
    echo "✅ Configuration VM validée"
    echo "   - Livebox: $LIVEBOX_IP"
    echo "   - Peer VPN: $VPN_PEER_IP"  
    echo "   - Gateway: $EFFECTIVE_GATEWAY via $EFFECTIVE_INTERFACE"
    return 0
}