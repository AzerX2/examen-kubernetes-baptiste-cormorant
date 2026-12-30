# CockroachDB : operator officiel, Secret chiffré, puis ressource CrdbCluster.

resource "helm_release" "crdb_operator" {
  name       = "crdb-operator"
  namespace  = "cockroach-operator"
  repository = "https://charts.cockroachdb.com/v2"
  chart      = "cockroachdb-operator-chart"
  version    = "1.2.0"
  timeout    = 600
  values     = [file("${local.values}/cockroachdb-operator.yaml")]
  depends_on = [kubectl_manifest.namespaces]
}

# L'operator installe ses CRD au démarrage de son pod : on attend qu'ils existent
resource "terraform_data" "crdb_operator_ready" {
  triggers_replace = [helm_release.crdb_operator.id]
  provisioner "local-exec" {
    command = join(" && ", [
      "kubectl --context ${var.kube_context} wait --for=create crd/crdbnodes.crdb.cockroachlabs.com --timeout=180s",
      "kubectl --context ${var.kube_context} wait --for=create crd/crdbclusters.crdb.cockroachlabs.com --timeout=180s",
      "kubectl --context ${var.kube_context} wait --for=condition=Established crd/crdbclusters.crdb.cockroachlabs.com crd/crdbnodes.crdb.cockroachlabs.com --timeout=60s",
      "kubectl --context ${var.kube_context} -n cockroach-operator rollout status deploy/cockroach-operator --timeout=180s",
    ])
  }
  depends_on = [helm_release.crdb_operator]
}

data "sops_file" "db" {
  source_file = "${local.manifests}/database/secret.sops.yaml"
}

resource "kubectl_manifest" "db_secret" {
  yaml_body  = data.sops_file.db.raw
  depends_on = [kubectl_manifest.namespaces]
}

resource "helm_release" "cockroachdb" {
  name       = "cockroachdb"
  namespace  = "db"
  repository = "https://charts.cockroachdb.com/v2"
  chart      = "cockroachdb-chart"
  version    = "26.4.4"
  timeout    = 900
  values     = [file("${local.values}/cockroachdb.yaml")]
  depends_on = [terraform_data.crdb_operator_ready, kubectl_manifest.db_secret]
}
