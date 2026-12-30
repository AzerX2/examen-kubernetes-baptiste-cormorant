# Variables et fonctions partagées par les scripts (à sourcer, pas à exécuter).
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

CLUSTER="${CLUSTER:-todolist}"
CTX="${KUBE_CONTEXT:-kind-$CLUSTER}"
# Toujours viser ce cluster, quel que soit le contexte kubectl courant
kubectl() { command kubectl --context "$CTX" "$@"; }

# Clé de déchiffrement SOPS (Git Bash : sops.exe attend un chemin C:/...)
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$PWD/secrets/age.key}"
if command -v cygpath >/dev/null 2>&1; then SOPS_AGE_KEY_FILE="$(cygpath -m "$SOPS_AGE_KEY_FILE")"; fi

exiger_cle() {
  [ -f "$SOPS_AGE_KEY_FILE" ] && return
  echo "Clé de déchiffrement introuvable : $SOPS_AGE_KEY_FILE"
  echo "Copier la clé fournie avec le rendu dans secrets/age.key"; exit 1
}

# vault <args> : CLI Vault exécutée dans le pod (aucune installation locale nécessaire)
vault() { kubectl -n vault exec -i vault-0 -- env VAULT_ADDR=http://127.0.0.1:8200 VAULT_TOKEN=root vault "$@"; }

# redirige <namespace> <service> <port local> <port distant> : port-forward fermé en fin de script.
# kubectl port-forward s'arrête dès qu'un pod refuse une connexion (fréquent au démarrage
# d'OpenSearch Dashboards) : il est relancé tant qu'on ne le ferme pas.
PF_PIDS=()
redirige() {
  ( trap 'kill "$pf" 2>/dev/null; exit 0' TERM
    while :; do
      command kubectl --context "$CTX" -n "$1" port-forward "svc/$2" "$3:$4" >/dev/null 2>&1 & pf=$!
      wait "$pf"; sleep 1
    done ) &
  PF_PIDS+=("$!")
  # « >/dev/null » et non « -o /dev/null » : sous Git Bash, curl.exe peut échouer à ouvrir ce chemin
  for _ in $(seq 1 60); do curl -s "http://127.0.0.1:$3/" >/dev/null && return 0; sleep 0.5; done
  echo "port-forward $2 impossible (port local $3 occupé ?)"; fermer_redirections; return 1
}
fermer_redirections() { [ "${#PF_PIDS[@]}" -eq 0 ] || kill "${PF_PIDS[@]}" 2>/dev/null || true; }
trap fermer_redirections EXIT

# curl vers l'Ingress local, sans dépendre du DNS ni du fichier hosts
app() { curl -sk --max-time 10 --resolve app.localhost:443:127.0.0.1 --resolve pki.app.localhost:443:127.0.0.1 "$@"; }
