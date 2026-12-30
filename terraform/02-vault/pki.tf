# Moteur PKI : Vault devient l'autorité de certification utilisée par cert-manager.
resource "vault_mount" "pki" {
  path                      = "pki"
  type                      = "pki"
  description               = "CA interne de l'application todolist"
  default_lease_ttl_seconds = 2592000   # 30 jours
  max_lease_ttl_seconds     = 315360000 # 10 ans
}

# La clé privée de la CA est générée dans Vault et n'en sort jamais (type internal).
resource "vault_pki_secret_backend_root_cert" "ca" {
  backend      = vault_mount.pki.path
  type         = "internal"
  common_name  = "Todolist Vault Root CA"
  organization = "Examen Kubernetes"
  issuer_name  = "todolist-root"
  key_type     = "ec"
  key_bits     = 256
  ttl          = "315360000"
}

resource "vault_pki_secret_backend_config_urls" "this" {
  backend                 = vault_mount.pki.path
  issuing_certificates    = ["${local.vault_in_k8}/v1/pki/ca"]
  crl_distribution_points = ["${local.vault_in_k8}/v1/pki/crl"]
}

resource "vault_pki_secret_backend_role" "app" {
  backend            = vault_mount.pki.path
  name               = "app-localhost"
  issuer_ref         = vault_pki_secret_backend_root_cert.ca.issuer_id
  allowed_domains    = ["app.localhost"]
  allow_bare_domains = true
  allow_subdomains   = true
  key_type           = "ec"
  key_bits           = 256
  max_ttl            = "2592000"
  ttl                = "2592000"
}

resource "vault_policy" "pki" {
  name   = "pki-app-localhost"
  policy = <<-EOT
    path "pki/sign/app-localhost" {
      capabilities = ["create", "update"]
    }
  EOT
}
