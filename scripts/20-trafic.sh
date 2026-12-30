#!/usr/bin/env bash
# Génère du trafic varié pour remplir les graphiques et les logs.
# Usage : bash scripts/20-trafic.sh [durée en secondes, 60 par défaut]
source "$(dirname "$0")/commun.sh"
fin=$((SECONDS + ${1:-60})); n=0; H=https://app.localhost; J=(-H 'Content-Type: application/json')
q() { app "$@" >/dev/null; }   # redirection : "-o" ne vaudrait que pour la première URL
while [ "$SECONDS" -lt "$fin" ]; do
  n=$((n+1))
  q "$H/" "$H/api/items" "$H/version"
  id=$(app -X POST "${J[@]}" -d "{\"title\":\"Tache de demonstration $n\"}" "$H/api/items" | sed -E 's/.*"id":([0-9]+).*/\1/')
  q -X PUT "${J[@]}" -d "{\"title\":\"Tache $n terminee\"}" "$H/api/items/$id"
  [ $((n % 6)) -eq 0 ] || q -X DELETE "$H/api/items/$id"
  [ $((n % 4)) -eq 0 ] && q "$H/api/error"
  [ $((n % 5)) -eq 0 ] && q "$H/api/items/999999"
done
echo "$n cycles de requêtes envoyés"
