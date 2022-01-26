variable "location" {
  type        = string
}


variable "management_group_name" {
  type        = string
}

variable "allowedVMImageOffers" {
  default = [""]
  type    = list(string)
}

variable "allowedVMImagePublishers" {
  default = [""]
  type    = list(string)
}

variable "allowedVMImageVersions" {
  default = [""]
  type    = list(string)
}

variable "allowedManagedImageOffers" {
  default = [""]
  type    = list(string)
}

variable "allowedManagedImagePublishers" {
  default = [""]
  type    = list(string)
}

variable "allowedVMImageId" {
  type        = string
  default     = ""
}


variable "exceptions" {
  default = []
  type    = list(string)
}


variable "aa_name" {
  default = "infra-cloudsecurity-aa"
}

variable "aa_rg" {
  default = "eon72372-cne2-systemcsc-rg"
}

variable "fake_depends_on" {
  type = any
  default = null
}

variable "effect" {
  type = string
  default = "Deny"
}