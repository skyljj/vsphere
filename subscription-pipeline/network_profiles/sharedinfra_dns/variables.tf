variable  "firewall" {
  type = object({
        name     = string
        rg_name  = string
        sub_id   = string
        next_hop_ip = string
        id = string
  })

}

variable "resource_group_name" {
  type        = string
}


variable "region" {
  type        = string
}


variable "tags" {
  type        = map(string)
}

