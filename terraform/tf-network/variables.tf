variable "rg" {
  default = ""
}

variable "identifier" {
  type        = string
}


variable "sub_name" {
  type        = string
}

variable "region" {
  type        = string
}

variable "vnet_address_space" {
  type        = list
}


variable  "subnets" {
  type = list(object({
        name        = string
        cidr_block  = string
        rt_id       = string
        nsg_id      = string
        use_privateendpoint = bool
        use_privatelink     = bool
        service_endpoints   = list(string)
        delegation      = object({
            name    = string
            service = string
        })
  }))
  default = []
}

variable  "hub_vnet" {
  type = object({
        name        = string
        id          = string
        rg_name     = string
        sub_id      = string
        next_hop_ip = string
  })
}


variable "regionshortcode" {
    type        = string
}


variable "dns_servers" {
  type        = list
  default     = []
}


variable "tags" {
  type        = map(string)
}

