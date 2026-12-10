output "postgresql_server_id" {
  description = "The resource ID of the PostgreSQL Flexible Server."
  value       = azurerm_postgresql_flexible_server.this.id
}

output "postgresql_server_fqdn" {
  description = "The fully-qualified domain name of the PostgreSQL Flexible Server (private DNS name)."
  value       = azurerm_postgresql_flexible_server.this.fqdn
}

output "postgresql_server_name" {
  description = "The name of the PostgreSQL Flexible Server."
  value       = azurerm_postgresql_flexible_server.this.name
}

output "postgresql_admin_login" {
  description = "The administrator login for the PostgreSQL Flexible Server."
  value       = azurerm_postgresql_flexible_server.this.administrator_login
}

output "postgresql_admin_password" {
  description = "The randomly generated administrator password for the PostgreSQL Flexible Server."
  value       = random_password.db_admin.result
  sensitive   = true
}

output "postgresql_database_name" {
  description = "The name of the application database created on the PostgreSQL Flexible Server."
  value       = azurerm_postgresql_flexible_server_database.app.name
}

output "private_dns_zone_id" {
  description = "The ID of the private DNS zone used by the PostgreSQL Flexible Server."
  value       = azurerm_private_dns_zone.postgres.id
}
