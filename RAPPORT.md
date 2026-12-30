# Rapport : examen Kubernetes

J'ai fait les cinq phases et les bonus. Les commandes pour lancer le projet sont dans
[DEPLOIEMENT.md](DEPLOIEMENT.md) et les captures d'écran sont à la fin de ce rapport.

## 1. Architecture finale

```mermaid
flowchart LR
  U([Navigateur]) -->|HTTPS| I["Ingress nginx"]
  subgraph todolist["todolist"]
    F["frontend x2"]
    B["backend x2"]
  end
  subgraph db["db"]
    C[("CockroachDB<br/>3 nœuds")]
  end
  I -->|"/"| F
  I -->|"/api"| B
  B -->|SQL| C
  M["cert-manager"] -->|certificat TLS| I
  V["Vault"] -->|comptes temporaires| C
  V -->|PKI| M
  P["Prometheus"] -->|"/metrics"| B
  G["Grafana"] --> P
  B -->|logs| L["Fluent Bit"]
  F -->|logs| L
  L --> O[("OpenSearch")]
  D["OpenSearch Dashboards"] --> O
```

L'application est dans le namespace `todolist` et la base dans `db`. Les autres outils ont chacun leur
namespace : `monitoring`, `vault`, `cert-manager`, `ingress-nginx`, `logging` et `cockroach-operator`.

L'utilisateur arrive sur l'Ingress en HTTPS. Les requêtes `/api` vont vers le backend et le reste vers
le frontend. Le backend contacte la base avec son nom complet,
`cockroachdb-public.db.svc.cluster.local`, car elle est dans un autre namespace.

## 2. Choix de la base de données

J'ai choisi CockroachDB avec son CRD, comme proposé en bonus. La base tourne sur 3 nœuds qui ont
chacun une copie des données, donc elle continue de répondre si un pod tombe. Avec un seul pod
PostgreSQL, l'application serait coupée le temps du redémarrage. CockroachDB utilise le même
protocole que PostgreSQL, ce qui permet de garder le backend, `psql` et le plugin Vault du sujet.

L'inconvénient est qu'elle consomme plus de mémoire. Pour une petite application comme celle-ci,
PostgreSQL aurait suffi.

J'ai fait deux réglages. `serial_normalization` donne des identifiants simples (1, 2, 3), car ceux de
CockroachDB sont trop grands pour JavaScript. J'ai aussi autorisé plusieurs pods de la base sur la
même machine, puisque mon cluster n'a qu'un seul nœud.

## 3. Décisions techniques

### Phase 1 : Kubernetes Core

- J'utilise kind à la place de Minikube. Il publie directement les ports 80 et 443, donc
  `https://app.localhost` fonctionne sans `minikube tunnel`.
- Le backend et le frontend ont 2 réplicas, avec les requests et limits du sujet.
- `/health` sert à la liveness et `/ready` à la readiness. Si la base est indisponible, le backend ne
  reçoit plus de trafic mais il n'est pas redémarré.
- Le ServiceAccount a un Role qui permet uniquement de créer des pods.
- Les volumes de la base (un PVC par nœud) sont décrits dans la ressource `CrdbCluster`.
- La table `items` est créée par un Job qui exécute `resources/init_db.py`, monté avec une ConfigMap.
- Bonus : les Secrets sont chiffrés avec SOPS et age. J'ai préféré SOPS à Sealed Secrets car la clé ne
  dépend pas du cluster. Elle est transmise à part.

### Phase 2 : Prometheus et Grafana

- Le ServiceMonitor lit `/metrics` toutes les 15 secondes et ajoute les labels `pod_name` et
  `namespace`.
- La PrometheusRule est celle du sujet. J'ai réglé Prometheus pour qu'il prenne en compte les
  ServiceMonitor et les règles de tous les namespaces.
- Le dashboard du sujet est importé avec une ConfigMap, que Grafana charge automatiquement. Son export
  est dans `docs/dashboard-grafana.json`.

### Phase 3 : Vault

- Vault est en mode dev, comme demandé. Il se connecte à la base avec un compte différent de celui du
  backend.
- Le rôle `ro` crée des comptes en lecture seule valables 1 heure (24 heures au maximum), avec les
  requêtes SQL du sujet. La rotation automatique est désactivée.
- Bonus : avec l'authentification Kubernetes, le pod `vault-agent-demo` obtient ses identifiants SQL
  grâce à son ServiceAccount, sans mot de passe dans son manifest. Le moteur `kubernetes` de Vault
  peut aussi créer des tokens temporaires pour accéder au cluster.

### Phase 4 : Ingress et HTTPS

- J'ai pris un `Issuer` et non un `ClusterIssuer`, car seule l'application en a besoin.
- cert-manager génère le Secret `app-localhost-tls`, utilisé par l'Ingress.
- Bonus : Vault sert d'autorité de certification avec son moteur PKI, et cert-manager lui fait signer
  un deuxième certificat. Il est utilisé sur `https://pki.app.localhost`, ce qui permet de voir les
  deux méthodes en même temps.

### Phase 5 : Logs

- OpenSearch, OpenSearch Dashboards et Fluent Bit utilisent les fichiers de configuration du sujet.
- kind utilise containerd, qui ajoute un en-tête à chaque ligne de log. J'ai donc ajouté le parser
  `cri` de Fluent Bit dans un petit fichier séparé, `helm-values/fluent-bit-kind.yaml`.
- J'ai réglé le format des logs d'Uvicorn pour qu'il corresponde au parser `uvicorn_access`.

### Bonus : Terraform

Tout le déploiement est fait avec Terraform, en deux étapes. `terraform/01-plateforme` installe les
charts Helm et applique les YAML du dossier `manifests/`. `terraform/02-vault` configure ensuite Vault
avec son provider, qui a besoin que Vault soit déjà démarré.

J'ai gardé les manifests en YAML au lieu de les réécrire en HCL, pour qu'ils restent lisibles et
utilisables avec `kubectl`.

## 4. CRD utilisés

| CRD | Outil | Rôle dans le projet |
|---|---|---|
| `ServiceMonitor` | Prometheus Operator | Indique à Prometheus de lire les métriques du backend |
| `PrometheusRule` | Prometheus Operator | Contient les 5 alertes du backend |
| `Issuer` | cert-manager | Source des certificats : un auto-signé et un relié à Vault |
| `Certificate` | cert-manager | Certificat voulu, cert-manager crée le Secret TLS |
| `CertificateRequest` | cert-manager | Demande de certificat, créée automatiquement |
| `CrdbCluster` | CockroachDB Operator | Décrit la base : 3 nœuds, stockage, TLS |

## 5. Limites du cluster local

J'utilise kind, mais les limites sont proches de celles de Minikube :

- Mon cluster n'a qu'un seul nœud. On peut perdre un pod, mais si la machine s'arrête, tout s'arrête.
- Les données sont stockées sur la machine et disparaissent si on supprime le cluster.
- Il n'y a pas de vrai LoadBalancer. L'Ingress écoute directement sur les ports 80 et 443 du nœud.
- La mémoire est limitée, donc OpenSearch n'a qu'un seul nœud.
- Le certificat est auto-signé, le navigateur affiche donc un avertissement.
- Vault est en mode dev et perd sa configuration s'il redémarre. Il faut alors relancer
  `scripts/02-deployer.sh`.

## 6. Captures d'écran

Les images sur fond sombre montrent la sortie des commandes.

### Phase 1 : application et base

L'application sur `https://app.localhost`.

![application](docs/captures/01-application-https.png)

Le bouton « Créer un pod de test ».

![pod de test](docs/captures/02-bouton-pod-de-test.png)

Les pods du cluster.

![pods](docs/captures/03-pods.png)

La console CockroachDB avec les 3 nœuds.

![cockroachdb](docs/captures/04-cockroachdb-console.png)

### Phase 2 : Prometheus et Grafana

Le ServiceMonitor découvert par Prometheus.

![targets](docs/captures/05-prometheus-targets.png)

Les métriques du backend.

![métriques](docs/captures/06-prometheus-metriques.png)

Les 5 alertes de la PrometheusRule.

![règles](docs/captures/07-prometheus-regles.png)

L'alerte `BackendDown` quand le backend est arrêté.

![alerte](docs/captures/08-prometheus-alerte-backenddown.png)

Le dashboard Grafana.

![grafana](docs/captures/09-grafana-dashboard.png)

### Phase 3 : Vault

Les moteurs de secrets, dont la base de données et Kubernetes.

![moteurs](docs/captures/10-vault-moteurs-de-secrets.png)

Le rôle `ro`.

![rôle](docs/captures/11-vault-role-ro.png)

Des identifiants dynamiques générés par Vault.

![identifiants](docs/captures/12-vault-identifiants-dynamiques.png)

Le test avec `alpine/psql` : la lecture fonctionne, l'ajout et la suppression sont refusés.

![psql](docs/captures/13-psql-lecture-seule.png)

Bonus : l'authentification Kubernetes.

![auth kubernetes](docs/captures/14-vault-auth-kubernetes.png)

Bonus : le pod `vault-agent-demo` et un token Kubernetes temporaire.

![vault agent](docs/captures/15-vault-agent.png)

### Phase 4 : HTTPS

Les CRD, l'Issuer, le Certificate, le Secret TLS et l'Ingress.

![cert-manager](docs/captures/16-cert-manager.png)

Bonus : l'application avec le certificat signé par Vault.

![pki](docs/captures/17-pki-app-localhost.png)

Bonus : les certificats dans la PKI de Vault.

![certificats](docs/captures/18-vault-pki-certificats.png)

Bonus : les logs d'audit de Vault.

![audit](docs/captures/19-vault-pki-audit.png)

### Phase 5 : logs

Les logs du backend et du frontend dans Discover.

![logs](docs/captures/20-opensearch-logs.png)

Le filtre par namespace et par pod.

![filtre](docs/captures/21-opensearch-filtre-pod.png)

L'index pattern `todolist*`.

![index pattern](docs/captures/22-opensearch-index-pattern.png)
