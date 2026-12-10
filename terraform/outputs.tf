output "network_security_groups_nsg_frontend_id" {
  value = module.network_security_groups.nsg_frontend_id
}

output "network_security_groups_nsg_backend_id" {
  value = module.network_security_groups.nsg_backend_id
}

output "network_security_groups_nsg_db_id" {
  value = module.network_security_groups.nsg_db_id
}

output "network_security_groups_nsg_private_endpoints_id" {
  value = module.network_security_groups.nsg_private_endpoints_id
}

output "private_endpoint_private_endpoint_id" {
  value = module.private_endpoint.private_endpoint_id
}

output "private_endpoint_private_endpoint_name" {
  value = module.private_endpoint.private_endpoint_name
}

output "private_endpoint_private_endpoint_private_ip" {
  value = module.private_endpoint.private_endpoint_private_ip
}

output "private_endpoint_private_dns_zone_id" {
  value = module.private_endpoint.private_dns_zone_id
}

output "private_endpoint_private_dns_zone_name" {
  value = module.private_endpoint.private_dns_zone_name
}

output "private_endpoint_private_dns_zone_link_id" {
  value = module.private_endpoint.private_dns_zone_link_id
}

output "private_endpoint_private_dns_a_record_fqdn" {
  value = module.private_endpoint.private_dns_a_record_fqdn
}
