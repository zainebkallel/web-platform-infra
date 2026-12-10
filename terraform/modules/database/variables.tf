variable "location" {
  description = "Contract value 'location'."
  type        = string
}

variable "name_prefix" {
  description = "Contract value 'name_prefix'."
  type        = string
}

variable "environment" {
  description = "Contract value 'environment'."
  type        = string
}

variable "pg_sku" {
  description = "Contract value 'pg_sku'."
  type        = string
}

variable "pg_storage_mb" {
  description = "Contract value 'pg_storage_mb'."
  type        = number
}

variable "resource_group_name" {
  description = "Resource group where the PostgreSQL server is deployed"
  type        = any
}

variable "db_subnet_id" {
  description = "Delegated subnet for PostgreSQL Flexible Server"
  type        = any
}

variable "vnet_id" {
  description = "VNet id needed to link the private DNS zone for PostgreSQL"
  type        = any
}
