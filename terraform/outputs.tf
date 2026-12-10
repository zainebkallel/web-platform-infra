output "nsg_nsg_frontend_id" {
  value = module.nsg.nsg_frontend_id
}

output "nsg_nsg_backend_id" {
  value = module.nsg.nsg_backend_id
}

output "nsg_nsg_db_id" {
  value = module.nsg.nsg_db_id
}

output "nsg_nsg_private_endpoints_id" {
  value = module.nsg.nsg_private_endpoints_id
}

output "backend_private_endpoint_private_endpoint_id" {
  value = module.backend_private_endpoint.private_endpoint_id
}

output "backend_private_endpoint_private_endpoint_name" {
  value = module.backend_private_endpoint.private_endpoint_name
}

output "backend_private_endpoint_private_endpoint_private_ip" {
  value = module.backend_private_endpoint.private_endpoint_private_ip
}

output "backend_private_endpoint_private_dns_zone_id" {
  value = module.backend_private_endpoint.private_dns_zone_id
}

output "backend_private_endpoint_private_dns_zone_name" {
  value = module.backend_private_endpoint.private_dns_zone_name
}

output "backend_private_endpoint_private_dns_zone_link_id" {
  value = module.backend_private_endpoint.private_dns_zone_link_id
}

output "backend_private_endpoint_private_dns_a_record_fqdn" {
  value = module.backend_private_endpoint.private_dns_a_record_fqdn
}
