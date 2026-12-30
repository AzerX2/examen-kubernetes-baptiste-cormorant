# --- Authentification Kubernetes : un pod se connecte à Vault avec son ServiceAccount,
#     sans aucun token statique.
resource "vault_auth_backend" "kubernetes" {
  type = "kubernetes"
}

resource "vault_kubernetes_auth_backend_config" "this" {
  backend         = vault_auth_backend.kubernetes.path
  kubernetes_host = "https://kubernetes.default.svc:443"
}

# Application : lecture des identifiants SQL dynamiques
resource "vault_kubernetes_auth_backend_role" "todolist" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "todolist"
  bound_service_account_names      = ["todolist-sa"]
  bound_service_account_namespaces = ["todolist"]
  token_policies                   = [vault_policy.db_ro.name]
  token_ttl                        = 3600
  token_max_ttl                    = 14400
}

# cert-manager : signature des certificats (voir pki.tf)
resource "vault_kubernetes_auth_backend_role" "cert_manager" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "cert-manager"
  bound_service_account_names      = ["vault-issuer"]
  bound_service_account_namespaces = ["todolist"]
  audience                         = "vault://todolist/vault-issuer"
  token_policies                   = [vault_policy.pki.name]
  token_ttl                        = 1200
}

# --- Moteur de secrets Kubernetes : Vault délivre des tokens Kubernetes temporaires.
resource "vault_kubernetes_secret_backend" "this" {
  path                      = "kubernetes"
  description               = "Tokens Kubernetes temporaires"
  kubernetes_host           = "https://kubernetes.default.svc:443"
  default_lease_ttl_seconds = 600
  max_lease_ttl_seconds     = 3600
}

resource "vault_kubernetes_secret_backend_role" "viewer" {
  backend                       = vault_kubernetes_secret_backend.this.path
  name                          = "todolist-viewer"
  allowed_kubernetes_namespaces = ["todolist"]
  service_account_name          = "todolist-viewer"
  token_default_ttl             = 600
  token_max_ttl                 = 3600
}

# --- Journal d'audit : chaque accès est tracé dans "kubectl -n vault logs vault-0"
resource "vault_audit" "stdout" {
  type    = "file"
  options = { file_path = "stdout" }
}
