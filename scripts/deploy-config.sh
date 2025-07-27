#!/bin/bash

# Script de déploiement des configurations VPN
# Génère etc/ depuis templates/ en utilisant les variables de .env

set -e

# Répertoire du script
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Charger les variables d'environnement
source "$PROJECT_ROOT/src/load-env.sh"
load_env

echo "🔧 Déploiement des configurations VPN..."

# Créer les répertoires de destination si nécessaire
mkdir -p "$PROJECT_ROOT/etc/xl2tpd"
mkdir -p "$PROJECT_ROOT/etc/ppp"

# Fonction pour remplacer les placeholders dans un template
deploy_template() {
    local template_file="$1"
    local output_file="$2"
    
    if [ ! -f "$template_file" ]; then
        echo "❌ Template $template_file introuvable"
        return 1
    fi
    
    echo "📄 Déploiement: $(basename "$template_file") → $(basename "$output_file")"
    
    # Remplacer les placeholders par les variables d'environnement
    sed -e "s|{{LIVEBOX_IP}}|$LIVEBOX_IP|g" \
        -e "s|{{LOCAL_IP}}|$LOCAL_IP|g" \
        -e "s|{{VPN_USERNAME}}|$VPN_USERNAME|g" \
        -e "s|{{VPN_PASSWORD}}|$VPN_PASSWORD|g" \
        -e "s|{{VPN_PSK}}|$VPN_PSK|g" \
        "$template_file" > "$output_file"
}

# Déployer tous les templates
deploy_template "$PROJECT_ROOT/templates/ipsec.conf.template" "$PROJECT_ROOT/etc/ipsec.conf"
deploy_template "$PROJECT_ROOT/templates/ipsec.secrets.template" "$PROJECT_ROOT/etc/ipsec.secrets"
deploy_template "$PROJECT_ROOT/templates/xl2tpd/xl2tpd.conf.template" "$PROJECT_ROOT/etc/xl2tpd/xl2tpd.conf"
deploy_template "$PROJECT_ROOT/templates/ppp/chap-secrets.template" "$PROJECT_ROOT/etc/ppp/chap-secrets"
deploy_template "$PROJECT_ROOT/templates/ppp/options.l2tpd.client.template" "$PROJECT_ROOT/etc/ppp/options.l2tpd.client"

# Définir les permissions correctes pour les fichiers sensibles
chmod 600 "$PROJECT_ROOT/etc/ipsec.secrets" "$PROJECT_ROOT/etc/ppp/chap-secrets" 2>/dev/null || true

echo "✅ Configuration déployée avec succès !"
echo "📁 Fichiers générés dans $PROJECT_ROOT/etc/"
echo ""
echo "💡 Pour appliquer en production :"
echo "   sudo cp -r $PROJECT_ROOT/etc/* /etc/"
echo "   sudo chmod 600 /etc/ipsec.secrets /etc/ppp/chap-secrets"