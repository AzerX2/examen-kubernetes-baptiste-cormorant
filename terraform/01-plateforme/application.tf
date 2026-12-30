# Application todolist : Terraform applique les YAML du dossier manifests/

data "sops_file" "backend" {
  source_file = "${local.manifests}/backend/secret.sops.yaml"
}

resource "kubectl_manifest" "backend_secret" {
  yaml_body  = data.sops_file.backend.raw
  depends_on = [kubectl_manifest.namespaces]
}

locals {
  # Tous les fichiers de l'application, sauf les secrets (chiffrés) et le Job (après la base)
  app_files = setsubtract(
    fileset(local.manifests, "{backend,frontend}/*.yaml"),
    ["backend/secret.sops.yaml", "backend/init-db-job.yaml"],
  )
  # Une entrée par document YAML : "backend/configmap.yaml#0", "backend/configmap.yaml#1"...
  app_docs = merge([
    for f in local.app_files : {
      for i, doc in split("\n---\n", replace(file("${local.manifests}/${f}"), "\r\n", "\n")) :
      "${f}#${i}" => doc
    }
  ]...)
}

resource "kubectl_manifest" "app" {
  for_each  = local.app_docs
  yaml_body = each.value
  # Les pods ne deviennent prêts qu'avec la base : ne pas bloquer ici
  wait_for_rollout = false
  depends_on       = [kubectl_manifest.backend_secret]
}

# Script du sujet, fourni au Job par une ConfigMap générée
resource "kubectl_manifest" "init_db_script" {
  yaml_body = yamlencode({
    apiVersion = "v1"
    kind       = "ConfigMap"
    metadata   = { name = "init-db-script", namespace = "todolist" }
    data       = { "init_db.py" = replace(file("${local.root}/resources/init_db.py"), "\r\n", "\n") }
  })
  depends_on = [kubectl_manifest.namespaces]
}

resource "kubectl_manifest" "init_db_job" {
  yaml_body  = file("${local.manifests}/backend/init-db-job.yaml")
  depends_on = [kubectl_manifest.app, kubectl_manifest.init_db_script, helm_release.cockroachdb]
}

# --- Phase 2 : ServiceMonitor, alertes et dashboard du sujet
resource "kubectl_manifest" "servicemonitor" {
  yaml_body  = file("${local.manifests}/monitoring/servicemonitor.yaml")
  depends_on = [helm_release.prometheus]
}

resource "kubectl_manifest" "prometheusrule" {
  yaml_body  = file("${local.manifests}/monitoring/prometheusrule.yaml")
  depends_on = [helm_release.prometheus]
}

resource "kubectl_manifest" "dashboard" {
  yaml_body = yamlencode({
    apiVersion = "v1"
    kind       = "ConfigMap"
    metadata = {
      name      = "dashboard-backend"
      namespace = "monitoring"
      labels    = { grafana_dashboard = "1" }
    }
    data = { "backend.json" = file("${local.root}/resources/dashboard.json") }
  })
  depends_on = [kubectl_manifest.namespaces]
}

# --- Phase 4 : certificat auto-signé et Ingress HTTPS
resource "kubectl_manifest" "issuer" {
  yaml_body  = file("${local.manifests}/cert-manager/issuer.yaml")
  depends_on = [helm_release.cert_manager]
}

resource "kubectl_manifest" "certificate" {
  yaml_body  = file("${local.manifests}/cert-manager/certificate.yaml")
  depends_on = [kubectl_manifest.issuer]
}

resource "kubectl_manifest" "ingress" {
  yaml_body  = file("${local.manifests}/ingress/ingress.yaml")
  depends_on = [helm_release.ingress_nginx, kubectl_manifest.certificate, kubectl_manifest.app]
}
