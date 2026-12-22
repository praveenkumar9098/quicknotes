# Shared by both environments: one resource group and one container registry (ACR).
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }

  # Empty on purpose: infra/scripts/tf.sh fills in the storage account details.
  backend "azurerm" {}
}

provider "azurerm" {
  features {}
}

# Not used here, but tf.sh sets it for every environment.
variable "state_storage_account" {
  type    = string
  default = ""
}

resource "random_string" "suffix" {
  length  = 4
  special = false
  upper   = false
}

resource "azurerm_resource_group" "shared" {
  name     = "rg-quicknotes-shared"
  location = "canadacentral"
  tags     = { app = "quicknotes", env = "shared", managed-by = "terraform" }
}

resource "azurerm_container_registry" "acr" {
  name                = "acrquicknotes${random_string.suffix.result}"
  resource_group_name = azurerm_resource_group.shared.name
  location            = azurerm_resource_group.shared.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = azurerm_resource_group.shared.tags
}

output "acr_id" {
  value = azurerm_container_registry.acr.id
}

output "acr_name" {
  value = azurerm_container_registry.acr.name
}

output "acr_login_server" {
  value = azurerm_container_registry.acr.login_server
}
