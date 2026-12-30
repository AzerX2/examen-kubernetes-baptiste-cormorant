# Outils de plateforme, versions épinglées.

resource "helm_release" "prometheus" {
  name       = "prometheus"
  namespace  = "monitoring"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = "96.13.1"
  timeout    = 900
  values     = [file("${local.values}/kube-prometheus-stack.yaml")]
  depends_on = [kubectl_manifest.namespaces]
}

resource "helm_release" "vault" {
  name       = "vault"
  namespace  = "vault"
  repository = "https://helm.releases.hashicorp.com"
  chart      = "vault"
  version    = "0.35.0"
  timeout    = 600
  values     = [file("${local.values}/vault.yaml")]
  depends_on = [kubectl_manifest.namespaces]
}

resource "helm_release" "cert_manager" {
  name       = "cert-manager"
  namespace  = "cert-manager"
  repository = "https://charts.jetstack.io"
  chart      = "cert-manager"
  version    = "v1.22.0"
  timeout    = 600
  values     = [file("${local.values}/cert-manager.yaml")]
  depends_on = [kubectl_manifest.namespaces]
}

resource "helm_release" "ingress_nginx" {
  name       = "ingress-nginx"
  namespace  = "ingress-nginx"
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  version    = "4.15.1"
  timeout    = 600
  values     = [file("${local.values}/ingress-nginx.yaml")]
  depends_on = [kubectl_manifest.namespaces]
}

# --- Phase 5 : OpenSearch, Dashboards et Fluent Bit avec les fichiers du sujet
resource "helm_release" "opensearch" {
  name       = "opensearch"
  namespace  = "logging"
  repository = "https://opensearch-project.github.io/helm-charts"
  chart      = "opensearch"
  version    = "3.11.0"
  timeout    = 900
  values     = [file("${local.root}/resources/values-opensearch.yaml")]
  depends_on = [kubectl_manifest.namespaces]
}

resource "helm_release" "opensearch_dashboards" {
  name       = "opensearch-dashboards"
  namespace  = "logging"
  repository = "https://opensearch-project.github.io/helm-charts"
  chart      = "opensearch-dashboards"
  version    = "3.10.0"
  timeout    = 900
  values     = [file("${local.root}/resources/values-opensearch-dashboards.yaml")]
  depends_on = [helm_release.opensearch]
}

resource "kubectl_manifest" "fluent_bit_parsers" {
  yaml_body  = file("${local.manifests}/logging/fluent-bit-custom-parsers.yaml")
  depends_on = [kubectl_manifest.namespaces]
}

resource "helm_release" "fluent_bit" {
  name       = "fluent-bit"
  namespace  = "logging"
  repository = "https://fluent.github.io/helm-charts"
  chart      = "fluent-bit"
  version    = "0.59.1"
  timeout    = 600
  values = [
    file("${local.root}/resources/values-fluentbit.yaml"), # fichier du sujet
    file("${local.values}/fluent-bit-kind.yaml"),          # complément pour kind
  ]
  depends_on = [kubectl_manifest.fluent_bit_parsers, helm_release.opensearch]
}
