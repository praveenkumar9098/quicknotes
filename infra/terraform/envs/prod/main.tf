# Prod: built to survive a datacenter failure. It costs more: run it briefly, then destroy it.
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }

  # Empty on purpose: infra/scripts/tf.sh fills in the storage account details.
  backend "azurerm" {}
}

provider "azurerm" {
  features {}
}

variable "state_storage_account" {
  description = "Terraform state storage account (set by tf.sh)"
  type        = string
}

# Read the shared environment's outputs (the ACR) from its state file.
data "terraform_remote_state" "shared" {
  backend = "azurerm"
  config = {
    resource_group_name  = "rg-tfstate"
    storage_account_name = var.state_storage_account
    container_name       = "tfstate"
    key                  = "quicknotes-shared.tfstate"
  }
}

module "app" {
  source = "../../modules/app-env"

  env               = "prod"
  vnet_cidr         = "10.30.0.0/16"
  aks_sku_tier      = "Standard"
  node_count        = 2
  node_vm_size      = "Standard_D2s_v5"
  node_zones        = ["1", "2", "3"]
  db_sku            = "GP_Standard_D2ds_v5"
  db_ha             = true
  db_backup_days    = 14
  kv_retention_days = 90
  acr_id            = data.terraform_remote_state.shared.outputs.acr_id
}

output "resource_group_name" { value = module.app.resource_group_name }
output "aks_name" { value = module.app.aks_name }
output "key_vault_name" { value = module.app.key_vault_name }
output "db_host" { value = module.app.db_host }
output "db_name" { value = module.app.db_name }
output "db_user" { value = module.app.db_user }

output "db_password" {
  value     = module.app.db_password
  sensitive = true
}
