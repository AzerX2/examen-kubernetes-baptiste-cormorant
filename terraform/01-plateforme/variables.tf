variable "kubeconfig" {
  type    = string
  default = "~/.kube/config"
}

variable "kube_context" {
  description = "Contexte kubectl visé : explicite, pour ne jamais déployer sur un autre cluster"
  type        = string
  default     = "kind-todolist"
}

locals {
  root      = "${path.module}/../.."
  manifests = "${local.root}/manifests"
  values    = "${local.root}/helm-values"
}
