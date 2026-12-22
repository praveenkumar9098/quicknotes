# One QuickNotes environment: network, database, Key Vault and AKS.
# The envs/nonprod and envs/prod folders both call this module, with different sizes.

data "azurerm_client_config" "current" {}

locals {
  name = "quicknotes-${var.env}"
  tags = merge({ app = "quicknotes", env = var.env, managed-by = "terraform" }, var.tags)
}

# Some names must be unique across all of Azure, so we add 4 random characters.
resource "random_string" "suffix" {
  length  = 4
  special = false
  upper   = false
}

# Terraform makes the database password itself; nobody types or sees it.
resource "random_password" "db" {
  length           = 32
  special          = true
  override_special = "-_"
  min_upper        = 1
  min_lower        = 1
  min_numeric      = 1
}

# ---------------- 1. Resource group ----------------
resource "azurerm_resource_group" "this" {
  name     = "rg-${local.name}"
  location = var.location
  tags     = local.tags
}

# ---------------- 2. Network ----------------
resource "azurerm_virtual_network" "this" {
  name                = "vnet-${local.name}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  address_space       = [var.vnet_cidr]
  tags                = local.tags
}

# cidrsubnet("10.20.0.0/16", 8, 1) = "10.20.1.0/24"
resource "azurerm_subnet" "aks" {
  name                 = "snet-aks"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [cidrsubnet(var.vnet_cidr, 8, 1)]
}

# The database subnet is "delegated": only Postgres servers can live in it.
resource "azurerm_subnet" "db" {
  name                 = "snet-db"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [cidrsubnet(var.vnet_cidr, 8, 2)]

  delegation {
    name = "postgres"
    service_delegation {
      name    = "Microsoft.DBforPostgreSQL/flexibleServers"
      actions = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
    }
  }
}

# NSG for the AKS subnet: let web traffic in from the internet (for the ingress).
resource "azurerm_network_security_group" "aks" {
  name                = "nsg-aks-${local.name}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags

  security_rule {
    name                       = "allow-web-in"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = ["80", "443"]
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "aks" {
  subnet_id                 = azurerm_subnet.aks.id
  network_security_group_id = azurerm_network_security_group.aks.id
}

# NSG for the database subnet: only the AKS subnet may reach Postgres (port 5432).
resource "azurerm_network_security_group" "db" {
  name                = "nsg-db-${local.name}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags

  security_rule {
    name                       = "allow-postgres-from-aks"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "5432"
    source_address_prefix      = cidrsubnet(var.vnet_cidr, 8, 1)
    destination_address_prefix = "*"
  }

  # The primary and standby database servers talk to each other inside this subnet.
  security_rule {
    name                       = "allow-within-db-subnet"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = cidrsubnet(var.vnet_cidr, 8, 2)
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "deny-other-vnet-in"
    priority                   = 4000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "VirtualNetwork"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "db" {
  subnet_id                 = azurerm_subnet.db.id
  network_security_group_id = azurerm_network_security_group.db.id
}

# Private DNS, so the app can find the private database by name.
resource "azurerm_private_dns_zone" "db" {
  name                = "${local.name}.private.postgres.database.azure.com"
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "db" {
  name                  = "link-${local.name}"
  resource_group_name   = azurerm_resource_group.this.name
  private_dns_zone_name = azurerm_private_dns_zone.db.name
  virtual_network_id    = azurerm_virtual_network.this.id
}

# ---------------- 3. Postgres (private, inside the VNet) ----------------
resource "azurerm_postgresql_flexible_server" "this" {
  name                          = "psql-${local.name}-${random_string.suffix.result}"
  resource_group_name           = azurerm_resource_group.this.name
  location                      = azurerm_resource_group.this.location
  version                       = "17"
  sku_name                      = var.db_sku
  storage_mb                    = 32768
  backup_retention_days         = var.db_backup_days
  delegated_subnet_id           = azurerm_subnet.db.id
  private_dns_zone_id           = azurerm_private_dns_zone.db.id
  public_network_access_enabled = false
  administrator_login           = "qnadmin"
  administrator_password        = random_password.db.result
  zone                          = var.db_ha ? "1" : null
  tags                          = local.tags

  # Prod only: a standby copy in another zone, which takes over if zone 1 fails.
  dynamic "high_availability" {
    for_each = var.db_ha ? [1] : []
    content {
      mode = "ZoneRedundant"
    }
  }

  # The DNS link must exist before the server, or creation fails.
  depends_on = [azurerm_private_dns_zone_virtual_network_link.db]

  # Azure picks or moves zones by itself; don't treat that as a change.
  lifecycle {
    ignore_changes = [zone, high_availability[0].standby_availability_zone]
  }
}

resource "azurerm_postgresql_flexible_server_database" "app" {
  name      = "quicknotes"
  server_id = azurerm_postgresql_flexible_server.this.id
  charset   = "UTF8"
  collation = "en_US.utf8"
}

# ---------------- 4. Key Vault (stores the database password) ----------------
resource "azurerm_key_vault" "this" {
  name                       = "kv-qn-${var.env}-${random_string.suffix.result}"
  resource_group_name        = azurerm_resource_group.this.name
  location                   = azurerm_resource_group.this.location
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  soft_delete_retention_days = var.kv_retention_days
  purge_protection_enabled   = false
  tags                       = local.tags
}

# Whoever runs Terraform (you, or the pipeline) may write secrets.
resource "azurerm_role_assignment" "kv_officer" {
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

# New roles take a minute or two to work; writing a secret before that fails with 403.
resource "time_sleep" "wait_for_rbac" {
  depends_on      = [azurerm_role_assignment.kv_officer]
  create_duration = "90s"
}

resource "azurerm_key_vault_secret" "db_password" {
  name         = "db-password"
  value        = random_password.db.result
  key_vault_id = azurerm_key_vault.this.id
  content_type = "password"
  depends_on   = [time_sleep.wait_for_rbac]
}

# ---------------- 5. AKS ----------------
resource "azurerm_kubernetes_cluster" "this" {
  name                = "aks-${local.name}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  dns_prefix          = "aks-${local.name}"
  sku_tier            = var.aks_sku_tier
  tags                = local.tags

  default_node_pool {
    name           = "system"
    node_count     = var.node_count
    vm_size        = var.node_vm_size
    vnet_subnet_id = azurerm_subnet.aks.id
    zones          = length(var.node_zones) > 0 ? var.node_zones : null

    upgrade_settings {
      max_surge = "10%"
    }
  }

  identity {
    type = "SystemAssigned"
  }

  # Pods get addresses from 192.168.0.0/16 (overlay), so the VNet stays small.
  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    pod_cidr            = "192.168.0.0/16"
    service_cidr        = "10.0.0.0/16"
    dns_service_ip      = "10.0.0.10"
  }

  # The AKS application routing add-on: a managed ingress controller.
  web_app_routing {
    dns_zone_ids = []
  }
}

# AKS may pull images from the shared ACR.
resource "azurerm_role_assignment" "acr_pull" {
  scope                = var.acr_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.this.kubelet_identity[0].object_id
}

# AKS may manage network settings in its own subnet (for load balancers).
resource "azurerm_role_assignment" "aks_network" {
  scope                = azurerm_subnet.aks.id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_kubernetes_cluster.this.identity[0].principal_id
}
