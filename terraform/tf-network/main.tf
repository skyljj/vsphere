provider "azurerm"{
    alias = "hub"
}

locals {
    tags = {
        created = formatdate("DD MMM YYYY hh:mm ZZZ", timestamp())
    }
}

data "azurerm_resource_group" "network" {
    name = var.rg != "" ? var.rg : format("eon11111-%s-system-rg", var. regionshortcode )
}

resource "azurerm_virtual_network" "vnets" {
  lifecycle {
      ignore_changes = [
          tags["created"]
      ]
  }
  name     = format("routable-%s-vnet-%s",var.regionshortcode, var.identifier)
  location = var.region
  resource_group_name = data.azurerm_resource_group.network.name
  address_space = var.vnet_address_space
  dns_servers   = var.dns_servers
  tags = merge(local.tags, var.tags)
}

resource "azurerm_template_deployment" "subnets" {
    count = length(var.subnets) == 0 ? 0 : 1
    name  = azurerm_virtual_network.vnets.name
    resource_group_name = data.azurerm_resource_group.network.name

    template_body = templatefile("${path.module}/arm_subnet.tmpl",{
        subnets   = var.subnets,
        vnet_name = azurerm_virtual_network.vnets.name,
    })

    deployment_mode = "Incremental"
}

resource "azurerm_virtual_network_peering" "spoke_peering" {
  name     = format("vnet%sto-hub", var.identifier)
  resource_group_name = data.azurerm_resource_group.network.name
  virtual_network_name = azurerm_virtual_network.vnets.name
  remote_virtual_network_id  = var.hub_vnet.id
  allow_virtual_network_access  = true
  allow_forwarded_traffic       = true 
}

resource "azurerm_virtual_network_peering" "hub_peering" {
  provider = azurerm.hub
  name     = format("hub-to-%s-vnet%s", var.sub_name, var.identifier)
  resource_group_name = var.hub_vnet.rg_name
  virtual_network_name = var.hub_vnet.name
  remote_virtual_network_id  = azurerm_virtual_network.vnets.id
  allow_virtual_network_access  = true
  allow_forwarded_traffic       = true 
}