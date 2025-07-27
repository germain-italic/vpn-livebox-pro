# VPN Livebox Pro 7

Les seuls scripts trouvables sur internet pour se connecter sous Linux au VPN L2TP/IPsec d'une Livebox Pro 7.

## Installation

### Prérequis
- Livebox Pro 7 avec service VPN activé et utilisateur créé
- UPnP activé sur la Livebox Pro 7

### Configuration
```bash
# 1. Configurer les paramètres
cp .env.example .env
nano .env

# 2. Générer les configurations
./scripts/deploy-config.sh
```

### Installation des dépendances
```bash
# Installer les paquets VPN
sudo apt update
sudo apt install xl2tpd ppp strongswan libcharon-extra-plugins libstrongswan-standard-plugins

# Déployer les configurations
sudo cp -r etc/* /etc/
sudo chmod 600 /etc/ipsec.secrets /etc/ppp/chap-secrets
sudo systemctl restart ipsec xl2tpd
```

### Utilisation
```bash
# Menu interactif
sudo ./scripts/menu.sh

# Commandes directes
sudo ./src/connect-livebox.sh
sudo ./src/check-livebox.sh
sudo ./src/disconnect-livebox.sh

# Options en ligne de commande
sudo ./scripts/menu.sh status
sudo ./scripts/menu.sh connect
sudo ./scripts/menu.sh disconnect
```

## Fonctionnalités

### 🔧 Configuration automatique
- **Templates sécurisés** : Les configurations sensibles sont générées depuis des templates
- **Déploiement automatique** : `./scripts/deploy-config.sh` génère toutes les configurations

### 🚀 Connexion VPN robuste
- **Tentatives multiples** : 3 tentatives de connexion L2TP avec redémarrage automatique xl2tpd
- **Routage automatique en VM** : Configuration automatique des routes pour un VPN fonctionnel
- **Validation complète** : Vérification de l'interface ppp0 et des routes avant validation

### 🔄 Déconnexion propre
- **Nettoyage automatique** : Arrêt propre des tunnels IPsec et L2TP
- **Restauration réseau** : Restauration automatique de la connectivité internet après déconnexion
- **Gestion DNS** : Sauvegarde et restauration des paramètres DNS

### 🧪 Infrastructure de test
- **VM isolée** : Test dans un environnement Vagrant/libvirt isolé
- **Tests automatisés** : Scripts de validation complète du VPN
- **Debugging intégré** : Scripts de diagnostic et de restauration

## Tests et développement

L'isolation des conteneurs Docker ne permet pas de tester L2TP/IPsec qui sur des modules réseau et des protocoles bas niveau (comme IPsec) nécessitant un accès direct au noyau. On utilise donc une vraie VM libvirt managée par Vagrant.

### VM de test automatisée (Vagrant + libvirt)

**Installation :**
```bash
# Linux/WSL2
wget -O - https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install vagrant
sudo apt install -y libvirt-dev libvirt-daemon-system libvirt-clients qemu-kvm bridge-utils
sudo usermod -a -G libvirt $(whoami)
vagrant plugin install vagrant-libvirt
newgrp libvirt

# macOS (non testé)
brew install vagrant libvirt qemu
vagrant plugin install vagrant-libvirt
```

**Utilisation :**
```bash
cd tests/
vagrant up --provider=libvirt

# Test automatisé complet
./test-vpn-auto.sh

# Test manuel
vagrant ssh
cd vpn-livebox-pro-7 && sudo ./scripts/menu.sh

# Gestion VM
vagrant halt
vagrant destroy
```

### Scripts de test VPN

**Test automatisé complet :**
```bash
cd tests/
# Test complet avec connexion + routage automatique
sudo ./vm-complete-vpn-test.sh
```

**Scripts utilitaires (si nécessaire) :**
```bash
cd tests/
# Routage manuel (uniquement si problème)
sudo ./vm-vpn-routing.sh enable   # Active routage via ppp0
sudo ./vm-vpn-routing.sh disable  # Restaure routage eth0
sudo ./vm-vpn-routing.sh status   # État du routage

# Restauration connectivité (si problème après déconnexion)
sudo ./vm-restore-network.sh

# Test de la solution robuste L2TP
sudo ./vm-test-solution2.sh
```

**Test d'infrastructure (déploiement seulement) :**
```bash
cd tests/
./test-vpn-auto.sh                    # Auto-détection VM
./test-vpn-auto.sh 22 192.168.X.Y     # IP spécifique
```

## Structure du projet

```
vpn-livebox-pro-7/
├── src/                            # Scripts VPN
├── templates/                      # Templates sécurisés
│   ├── ipsec.conf.template
│   ├── ipsec.secrets.template
│   ├── xl2tpd/xl2tpd.conf.template
│   └── ppp/
├── scripts/                        # Utilitaires
│   ├── menu.sh                     # Interface utilisateur
│   └── deploy-config.sh            # Déploiement
├── etc/                            # Configurations générées
├── tests/                          # Infrastructure de test
│   ├── test-vpn-auto.sh            # Test automatisé infrastructure
│   ├── vm-complete-vpn-test.sh     # Test VPN complet automatique
│   ├── vm-vpn-routing.sh           # Routage VPN (utilitaire VM)
│   ├── vm-restore-network.sh       # Restauration connectivité
│   ├── vm-test-solution2.sh        # Test solution L2TP robuste
│   └── Vagrantfile                 # Configuration VM
├── .env.example                    # Template configuration
└── .env                            # Configuration locale
```

## Dépannage

### Logs
```bash
journalctl -u xl2tpd -f
journalctl -u ipsec -f
sudo systemctl status ipsec xl2tpd
```

### VM Vagrant
```bash
cd tests/
vagrant status
vagrant reload
vagrant destroy -f && vagrant up --provider=libvirt
```

### Problèmes courants

**🔧 Configuration et déploiement :**
- **Variables manquantes** : Vérifier que `.env` est configuré avec `VPN_USERNAME`, `VPN_PASSWORD`, `VPN_PSK`, `LIVEBOX_IP`
- **Permissions fichiers** : `sudo chmod 600 /etc/ipsec.secrets /etc/ppp/chap-secrets` après déploiement
- **Configuration non déployée** : Lancer `./scripts/deploy-config.sh` avant connexion

**🌐 Connexion VPN :**
- **ppp0 ne se crée pas** : Le script utilise maintenant 3 tentatives avec redémarrage xl2tpd automatique
- **VPN connecté mais pas d'internet** : En VM, le routage est automatique. En production, vérifier les routes manuellement
- **Déconnexion sans internet** : Le script restaure automatiquement la connectivité. Si problème, utiliser `./tests/vm-restore-network.sh`

**🖥️ VM et tests :**
- **Libvirt non trouvé** : `sudo systemctl status libvirtd`
- **Permissions VM** : Ajouter utilisateur au groupe `libvirt`
- **Plugin manquant** : `vagrant plugin install vagrant-libvirt`
- **Box non trouvée** : Utiliser `--provider=libvirt`
- **VM sans internet après VPN** : Normale - utiliser `sudo ./tests/vm-restore-network.sh`