resource "azurerm_virtual_network" "vn-azure_firewall" {
  name                = "azurefirewall-vn-001"
  resource_group_name = azurerm_resource_group.rg-azure-firewall.name
  address_space       = [var.net-cidr]
  location            = var.location
}

resource "azurerm_subnet" "sn-azure_firewall" {
  name                 = "AzureFirewallSubnet"
  resource_group_name  = azurerm_resource_group.rg-azure-firewall.name
  virtual_network_name = azurerm_virtual_network.vn-azure_firewall.name
  address_prefixes     = [var.net-firewallsn]

}

resource "azurerm_subnet_route_table_association" "sn-azure_firewall-ro" {
  route_table_id = azurerm_route_table.rt-azure_firewall_subnet.id
  subnet_id = azurerm_subnet.sn-azure_firewall.id
}