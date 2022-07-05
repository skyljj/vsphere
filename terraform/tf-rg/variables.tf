variable "location" {
  type        = string
}


variable "eonid" {
  type        = string
}

variable "name" {
  type        = string
}


variable  "roles" {
  type = list(object({
        id = string
        role = string
  }))
  default = []

}

variable "sub_id" {
  type        = string
}


variable "region_short_code" {
  default = {
      chinaeast = "cne"
      chinaeast2 = "cne2"
  }
}


variable "additional_tags" {
  type        = map(string)
}
