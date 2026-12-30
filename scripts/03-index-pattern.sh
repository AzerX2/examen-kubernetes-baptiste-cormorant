#!/usr/bin/env bash
# Crée l'index pattern "todolist*" (@timestamp) par l'API d'OpenSearch Dashboards.
# Équivalent de Dashboards Management > Index patterns > Create index pattern. Rejouable.
source "$(dirname "$0")/commun.sh"
kubectl -n logging rollout status statefulset/opensearch-cluster-master --timeout=600s || exit 1
kubectl -n logging rollout status deploy/opensearch-dashboards --timeout=600s || exit 1
redirige logging opensearch-dashboards 5601 5601 || exit 1
U=http://127.0.0.1:5601; H=(-H 'osd-xsrf: true' -H 'Content-Type: application/json')
for _ in $(seq 1 90); do curl -sf "$U/api/status" >/dev/null && break; sleep 2; done
curl -sf -X POST "$U/api/saved_objects/index-pattern/todolist?overwrite=true" "${H[@]}" \
  -d '{"attributes":{"title":"todolist*","timeFieldName":"@timestamp"}}' >/dev/null &&
curl -sf -X POST "$U/api/opensearch-dashboards/settings" "${H[@]}" \
  -d '{"changes":{"defaultIndex":"todolist"}}' >/dev/null &&
echo "Index pattern todolist* prêt" || { echo "Échec de la création de l'index pattern"; exit 1; }
