output "resource_group_resource_group_name" {
  value = module.resource_group.resource_group_name
}

output "network_vnet_id" {
  value = module.network.vnet_id
}

output "network_frontend_subnet_id" {
  value = module.network.frontend_subnet_id
}

output "network_backend_subnet_id" {
  value = module.network.backend_subnet_id
}

output "network_db_subnet_id" {
  value = module.network.db_subnet_id
}

output "network_private_endpoints_subnet_id" {
  value = module.network.private_endpoints_subnet_id
}

output "app_services_service_plan_id" {
  value = module.app_services.service_plan_id
}

output "app_services_frontend_app_name" {
  value = module.app_services.frontend_app_name
}

output "app_services_frontend_app_id" {
  value = module.app_services.frontend_app_id
}

output "app_services_frontend_default_hostname" {
  value = module.app_services.frontend_default_hostname
}

output "app_services_frontend_principal_id" {
  value = module.app_services.frontend_principal_id
}

output "app_services_backend_app_name" {
  value = module.app_services.backend_app_name
}

output "app_services_backend_app_id" {
  value = module.app_services.backend_app_id
}

output "app_services_backend_default_hostname" {
  value = module.app_services.backend_default_hostname
}

output "app_services_backend_principal_id" {
  value = module.app_services.backend_principal_id
}

output "database_postgresql_server_id" {
  value = module.database.postgresql_server_id
}

output "database_postgresql_server_fqdn" {
  value = module.database.postgresql_server_fqdn
}

output "database_postgresql_server_name" {
  value = module.database.postgresql_server_name
}

output "database_postgresql_admin_login" {
  value = module.database.postgresql_admin_login
}

output "database_postgresql_admin_password" {
  value     = module.database.postgresql_admin_password
  sensitive = true
}

output "database_postgresql_database_name" {
  value = module.database.postgresql_database_name
}

output "database_private_dns_zone_id" {
  value = module.database.private_dns_zone_id
}
