#!/bin/bash

# Fonction pour charger les variables d'environnement
load_env() {
    local env_file="$1"
    
    # Auto-détection du fichier .env si non spécifié
    if [ -z "$env_file" ]; then
        if [ -f "./.env" ]; then
            env_file="./.env"
        elif [ -f "../.env" ]; then
            env_file="../.env"
        else
            env_file="../.env"  # Fallback pour message d'erreur
        fi
    fi
    
    if [ ! -f "$env_file" ]; then
        echo "❌ Fichier de configuration $env_file introuvable"
        echo "💡 Copiez .env.example vers .env et configurez vos valeurs :"
        echo "   cp .env.example .env"
        echo "   nano .env"
        exit 1
    fi
    
    # Charger les variables en ignorant les commentaires et lignes vides
    while IFS= read -r line || [ -n "$line" ]; do
        # Ignorer commentaires et lignes vides
        if [[ "$line" =~ ^[[:space:]]*# ]] || [[ -z "${line// }" ]]; then
            continue
        fi
        
        # Exporter la variable
        if [[ "$line" =~ ^[A-Z_][A-Z0-9_]*= ]]; then
            export "$line"
        fi
    done < "$env_file"
}

# Fonction de validation des variables requises
validate_env() {
    local missing_vars=()
    
    # Vérifier les variables obligatoires
    [[ -z "$LIVEBOX_IP" ]] && missing_vars+=("LIVEBOX_IP")
    [[ -z "$VPN_USERNAME" ]] && missing_vars+=("VPN_USERNAME")
    [[ -z "$VPN_PASSWORD" ]] && missing_vars+=("VPN_PASSWORD")
    [[ -z "$VPN_PSK" ]] && missing_vars+=("VPN_PSK")
    
    # Vérifier les variables réseau obligatoires
    [[ -z "$VPN_PEER_IP" ]] && missing_vars+=("VPN_PEER_IP")
    [[ -z "$LOCAL_GATEWAY" ]] && missing_vars+=("LOCAL_GATEWAY") 
    [[ -z "$LOCAL_INTERFACE" ]] && missing_vars+=("LOCAL_INTERFACE")
    
    # Variables optionnelles avec fallbacks minimaux si vraiment absentes
    VPN_CLIENT_IP="${VPN_CLIENT_IP:-auto}"
    DNS_PRIMARY="${DNS_PRIMARY:-auto}"
    DNS_SECONDARY="${DNS_SECONDARY:-auto}"
    
    # Variables pour VM si on est dans Vagrant
    if [[ -f "/home/vagrant/.profile" ]]; then
        [[ -z "$VM_GATEWAY" ]] && missing_vars+=("VM_GATEWAY")
        [[ -z "$VM_INTERFACE" ]] && missing_vars+=("VM_INTERFACE") 
        echo "🧪 Mode VM détecté"
    else
        # En production, vérifier LOCAL_* si VM_* pas définis
        [[ -z "$VM_GATEWAY" && -z "$LOCAL_GATEWAY" ]] && missing_vars+=("LOCAL_GATEWAY")
        [[ -z "$VM_INTERFACE" && -z "$LOCAL_INTERFACE" ]] && missing_vars+=("LOCAL_INTERFACE")
    fi
    
    if [[ ${#missing_vars[@]} -gt 0 ]]; then
        echo "❌ Variables manquantes dans .env: ${missing_vars[*]}"
        echo "💡 Copiez .env.example vers .env et configurez les variables requises"
        exit 1
    fi
    
    # Export des variables calculées
    export VPN_PEER_IP VPN_CLIENT_IP DNS_PRIMARY DNS_SECONDARY
    export LOCAL_GATEWAY LOCAL_INTERFACE VM_GATEWAY VM_INTERFACE
    
    echo "✅ Configuration environnement chargée"
}