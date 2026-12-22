output "resource_group_name" {
  value = azurerm_resource_group.this.name
}

output "aks_name" {
  value = azurerm_kubernetes_cluster.this.name
}

output "key_vault_name" {
  value = azurerm_key_vault.this.name
}

output "db_host" {
  value = azurerm_postgresql_flexible_server.this.fqdn
}

output "db_name" {
  value = azurerm_postgresql_flexible_server_database.app.name
}

output "db_user" {
  value = azurerm_postgresql_flexible_server.this.administrator_login
}

# sensitive = true: Terraform hides it in normal output.
# The pipeline reads it with "terraform output -raw db_password".
output "db_password" {
  value     = random_password.db.result
  sensitive = true
}
