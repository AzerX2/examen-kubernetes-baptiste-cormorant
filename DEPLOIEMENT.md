# Lancer le projet

## Prérequis

Docker (8 Go de mémoire), kind, kubectl, Terraform et bash (Git Bash sous Windows). Les ports 80 et 443
doivent être libres.

Les secrets sont chiffrés avec SOPS. Copier la clé fournie avec le rendu dans `secrets/age.key`.

## Installation

```bash
bash scripts/00-cluster.sh     # cluster kind
bash scripts/01-images.sh      # build et chargement des images
bash scripts/02-deployer.sh    # déploiement complet avec Terraform
```

L'application est sur https://app.localhost (certificat auto-signé, accepter l'avertissement).

## Accès

| Interface | Commande | Adresse |
|---|---|---|
| Grafana (`admin`) | `kubectl port-forward svc/prometheus-grafana 3000:80 -n monitoring` | http://localhost:3000 |
| Prometheus | `kubectl port-forward svc/prometheus-kube-prometheus-prometheus 9090 -n monitoring` | http://localhost:9090 |
| Vault (token `root`) | `kubectl port-forward svc/vault 8200 -n vault` | http://localhost:8200 |
| OpenSearch Dashboards | `kubectl port-forward svc/opensearch-dashboards 5601 -n logging` | http://localhost:5601 |

Mot de passe Grafana :

```bash
kubectl get secret prometheus-grafana -n monitoring -o jsonpath="{.data.admin-password}" | base64 -d
```

## Tests

```bash
bash scripts/20-trafic.sh 60          # génère du trafic pour Grafana et OpenSearch
bash scripts/11-test-vault-psql.sh    # identifiants dynamiques, écriture refusée
bash scripts/99-detruire.sh           # supprime le cluster
```
