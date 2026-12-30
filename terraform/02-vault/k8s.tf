# Objets Kubernetes qui ont besoin de Vault configuré : Issuer Vault, Certificate,
# Ingress pki.app.localhost, RBAC du moteur Kubernetes et démo Vault Agent.
data "kubectl_path_documents" "vault" {
  pattern = "${local.manifests}/vault/*.yaml"
}

resource "kubectl_manifest" "vault" {
  for_each  = data.kubectl_path_documents.vault.manifests
  yaml_body = each.value

  depends_on = [
    vault_database_secret_backend_role.ro,
    vault_kubernetes_auth_backend_config.this,
    vault_kubernetes_auth_backend_role.todolist,
    vault_kubernetes_auth_backend_role.cert_manager,
    vault_kubernetes_secret_backend_role.viewer,
    vault_pki_secret_backend_role.app,
  ]
}
