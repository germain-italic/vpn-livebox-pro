#!/bin/bash

if ip addr show ppp0 &>/dev/null; then
  echo "✅ VPN UP"
  echo "IP locale : $(ip -4 addr show dev ppp0 | grep inet | awk '{print $2}' | cut -d'/' -f1)"
  echo "Passerelle : $(ip -4 addr show dev ppp0 | grep inet | awk '{print $4}')"
  echo "🌍 IP publique :"
  curl -s https://monip.org | grep -oP '(?<=IP : )[0-9.]+'
  echo "🧭 Table de routage :"
  ip route
else
  echo "❌ VPN DOWN"
fi