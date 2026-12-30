terraform {
  required_version = ">= 1.8"
  required_providers {
    vault   = { source = "hashicorp/vault", version = "~> 5.0" }
    kubectl = { source = "alekc/kubectl", version = "~> 2.1" }
    sops    = { source = "carlpett/sops", version = "~> 1.1" }
  }
}

# Vault en mode dev, joint par port-forward (voir scripts/02-deployer.sh)
provider "vault" {
  address         = var.vault_addr
  token           = var.vault_token
  skip_tls_verify = true
}

provider "kubectl" {
  config_path    = var.kubeconfig
  config_context = var.kube_context
}

provider "sops" {}
