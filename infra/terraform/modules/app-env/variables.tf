variable "env" {
  description = "Environment name: nonprod or prod"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "canadacentral"
}

variable "vnet_cidr" {
  description = "Address range of this environment's VNet, e.g. 10.20.0.0/16"
  type        = string
}

variable "aks_sku_tier" {
  description = "AKS tier: Free (no SLA) or Standard (uptime SLA)"
  type        = string
}

variable "node_count" {
  description = "Number of AKS nodes"
  type        = number
}

variable "node_vm_size" {
  description = "Size of each AKS node"
  type        = string
}

variable "node_zones" {
  description = "Availability zones for the nodes; empty list = no zones"
  type        = list(string)
  default     = []
}

variable "db_sku" {
  description = "Postgres size, e.g. B_Standard_B1ms (cheap) or GP_Standard_D2ds_v5"
  type        = string
}

variable "db_ha" {
  description = "true = keep a standby copy of the database in another zone"
  type        = bool
  default     = false
}

variable "db_backup_days" {
  description = "How many days of database backups to keep (7-35)"
  type        = number
  default     = 7
}

variable "kv_retention_days" {
  description = "How long a deleted Key Vault secret can be recovered (7-90)"
  type        = number
  default     = 7
}

variable "acr_id" {
  description = "ID of the shared container registry, so AKS can pull images"
  type        = string
}

variable "tags" {
  description = "Extra tags for every resource"
  type        = map(string)
  default     = {}
}
