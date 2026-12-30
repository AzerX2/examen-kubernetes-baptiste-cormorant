variable "kubeconfig" {
  type    = string
  default = "~/.kube/config"
}

variable "kube_context" {
  type    = string
  default = "kind-todolist"
}

variable "vault_addr" {
  type    = string
  default = "http://127.0.0.1:8200"
}

variable "vault_token" {
  description = "Token root du mode dev, fixé à \"root\" par le sujet"
  type        = string
  default     = "root"
}

locals {
  manifests   = "${path.module}/../../manifests"
  db_host     = "cockroachdb-public.db.svc.cluster.local"
  vault_in_k8 = "http://vault.vault.svc.cluster.local:8200"
}
