variable "location" {
  description = "Contract value 'location'."
  type        = string
}

variable "address_space" {
  description = "Contract value 'address_space'."
  type        = string
}

variable "name_prefix" {
  description = "Contract value 'name_prefix'."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group where the VNet and subnets are deployed"
  type        = any
}
