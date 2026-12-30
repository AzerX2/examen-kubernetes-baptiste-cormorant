terraform {
  required_version = ">= 1.8"
  required_providers {
    helm    = { source = "hashicorp/helm", version = "~> 3.0" }
    kubectl = { source = "alekc/kubectl", version = "~> 2.1" }
    sops    = { source = "carlpett/sops", version = "~> 1.1" }
  }
}

provider "helm" {
  kubernetes = {
    config_path    = pathexpand(var.kubeconfig)
    config_context = var.kube_context
  }
}

provider "kubectl" {
  config_path    = var.kubeconfig
  config_context = var.kube_context
}

# Clé privée lue dans la variable d'environnement SOPS_AGE_KEY_FILE
provider "sops" {}
