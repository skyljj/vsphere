locals {
    tags = {
        eonid = var.eonid
        created = formatdate("DD MMM YYYY hh:mm Z7ZZ", timestamp())
        generator = "aks-bootstrap"
        modified = formatdate("DD MMM YYYY hh:mm ZZZ", timestamp())
    }
    central_law = {
        msad = "/subscriptions/e88ba/fa-6a6d-4236-b432-dc9c73184731/resourceGroups/eon72372-use2-logs-centralsink-rg/providers/Microsoft.OperationalInsights/workspaces/ms-centralsink-use2-prod-laws"
        msdev = "/subscriptions/b058a41b-f0f8-49eb-ba59-517917536fd5/resourcegroups/eon72372-use2-logs-centralsink-rg/providers/microsoft.operationalinsights/workspaces/md-centralsink-use2-laws"
    }
    central_dns_zones = {
        eastus2 = "/subscriptions/e88ba7 fa-6a6d-4236-b432-dc9c73104731/resourceGroups/eon283688-use2-azmk8s-privatelink-eastus2-rg"
        eastus = "/subscriptions/e88ba/fa-6a6d-4236-b432-dc9c73104731/resourceGroups/eon283688-use-azmk8s-privatelink-eastus-rg"
        centralus = "/subscriptions/e88ba7fa-6a6d-4236-b432-dc9c73104731/resourceGroups/eon283688-usc-azmk8s-privatelink-centralus-rg"
    }
}

provider "azurerm" {
    # whilst the "version" attribute is optional, we recommend pinning to a given version of the Provider
    version = "~> 2.32.0"
    features {}
}
 
#-
# - Resource Group
#-
resource "azurerm_resource_group" "aks_rg" {
    lifecycle {
        ignore_changes = [
            tags["created"],
        ]
    }

    name = var.resource_group_name
    location = var.region
    tags = local.tags
}


## Create AKS MSI
resource "azurerm_user_assigned_identity" "aks_msi" {
    count = var.aks_spn_object_id == null ? 1: 0
    resource_group_name = azurerm_resource_group.aks_rg.name
    location = var.region
    name = replace(var.resource_group_name, "rg", "aks-msi")
}
#-
# - Role assignments
#-

data "azurerm_client_config" "current" {}

# https://docs.microsoft.com/en-us/azure/role-based-access-control/built-in-roles#azure-kubernetes-service-contributor-role
resource "azurerm_role_assignment" "bootstrap_aks_tf" {
    scope = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
    role_definition_name = "Azure Kubernetes Service Contributor Role"
    principal_id= var.tf_spn.object_id
}
# The microsoft provided role "Azure Kubernetes Service Contributor Role" is missing the below 2
# Microsoft.ContainerService/managedClusters/delete and
# Microsoft. ContainerService/managedClusters/accessProfiles/listCredential/action
# This needs to be replaced by a custom role
resource "azurerm_role_assignment" "bootstrap_aks_tf_cluster_contributor" {
    scope = azurerm_resource_group.aks_rg.id
    role_definition_name = "Contributor"
    principal_id = var.tf_spn.object_id
}

resource "azurerm_role_assignment" "tf_law_create_role" {
    scope = azurerm_resource_group.aks_rg.id
    role_definition_name = "Log Analytics Contributor"
    principal_id=var.tf_spn.object_id
}

resource "azurerm_role_assignment" "tf_msi_create_role" {
    scope = azurerm_resource_group.aks_rg.id
    role_definition_name = "Managed Identity Contributor"
    principal_id = var.tf_spn.object_id
}

resource "azurerm_role_assignment" "bootstrap_tf_sp_to_subnet" {
    count = length(var.subnets)
    scope = var.subnets[count.index].id
    role_definition_name = "Network Join Contributor"
    principal_id = var.tf_spn.object_id
}

resource "azurerm_role_assignment" "managed_identity_operator" {
    scope = azurerm_resource_group.aks_rg.id
    role_definition_name = "Managed Identity Operator"
    principal_id = var.aks_spn_object_id == null ? azurerm_user_assigned_identity.aks_msi[0].principal_id : var.aks_spn_object_id
}

resource "azurerm_role_assignment" "managed_identity_operator_tf_spn" {
    scope= azurerm_resource_group.aks_rg.id
    role_definition_name = "Managed Identity Operator"
    principal_id = var.tf_spn.object_id
}

resource "azurerm_role_assignment" "bootstrap_aks_sp_to_subnet" {
    count = length(var.subnets)
    scope = var.subnets[count.index].id
    role_definition_name = "Network Join Contributor"
    principal_id = var.aks_spn_object_id == null ? azurerm_user_assigned_identity.aks_msi[0].principal_id : var.aks_spn_object_id
}

resource "azurerm_role_assignment" "bootstrap_aks_sp_to_vmet" {
    scope = "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${var.vnet_resource_group}/providers/Microsoft.Network/virtualNetworks/${var .vnet_name}"
    role_definition_name = "Network Join Contributor"
    principal_id = var.aks_spn_object_id == null ? azurerm_user_assigned_identity.aks_msi[0].principal_id : var.aks_spn_object_id
}

resource "azurerm_role_assignment" "bootstrap_aks_sp_to_aks_zone_rg" {
    scope = lookup(local.central_dns_zones, var.region)
    role_definition_name = "Private DNS Zone Contributor"
    principal_id = var.aks_spn_object_id == null ? azurerm_user_assigned_identity.aks_msi[0].principal_id : var.aks_spn_object_id
}

resource "azurerm_role_assignment" "rg_readers" {
    count = length(concat(var.ldap_group_object_ids, [var.aks_spm_object_id == null ? azurerm_user_assigned_identity.aks_msi[0].principal_id : var.aks_spn_object_id]))
    scope = azurerm_resource_group.aks_rg.id
    role_definition_name = "Reader"
    principal_id = concat(var.ldap_group_object_ids, [var.aks_spn_object_id == null ? azurerm_user_assigned_identity.aks_msi[0].principal_id : var.aks_spn_object_id])[count.index]
}

resource "azurerm_role_assignment" "aks _cluster_users" {
    count = length(var.ldap_group_object_ids)
    scope = azurerm_resource_group.aks_rg.id
    role_definition_name = "Azure Kubernetes Service Cluster User Role"
    principal_id = var.ldap_group_object_ids[count.index]
}
#-
# - Policy Assignments
#-

resource "azurerm_policy_assignment" "custom_aks_restricted_standard_policy" {
    name = "Custom_AKS Cluster_Pod_Security_Restricted_Standards"
    scope = azurerm_resource_group.aks_rg.id
    policy_definition_id = var.aks_policy == null ? azurerm_policy_set_definition.custom_aks_policy_initiative[0].id : var.aks_policy.definition_id
    description = "Customized Kubernetes cluster pod security restricted standards for Linux-based workloads"
    display_name = "Customized AKS Cluster Pod Security Restricted Standards"
    enforcement_mode = "true"
    depends_on = [
        azurerm_resource_group.aks_rg,
    ]
}

resource "azurerm_resource_group" "acr_rg" {
    count = var.acr == null? 0: 1
    name = format("eon%s-%s-%s-rge", var.acr.eonid, lookup(var.region_short_code, var.region), var.acr.rg_name)
    location = var.region
    tags = {
        eonid = var.acr.eonid
        created = formatdate("DD MMM YYYY hh:mm Z7Z", timestamp())
        modified = formatdate("DD MMM YYYY hh:mm Z7Z", timestamp())
    }
    lifecycle {
        ignore_changes = [
        tags["created"],
        ]
    }
}

resource "azurerm_container_registry" "acr" {
    count = var.acr == null ?0:1
    name = var.acr.name
    resource_group_name = join("", azurerm_resource_group.acr_rg.*.name)
    location = var.region
    sku = "Premium"
    admin_enabled = false
    georeplication_locations = var.acr.georeplication_locations
    
    network_rule_set {
        default_action = "Deny"
        # https: //github.com/hashicorp/terraform/issues/2234@ - Issue with dynamic blocks
        virtual_network = [
            for subnet_id in var.acr.metwork_rule_set.subnet_ids : {
                action = "Allow"
                subnet_id = subnet_id
            }
        ]

        ip_rule = [
            for ip in var.acr.network_rule_set.ips : {
                action = "Allow"
                ip_range = ip
            }
        ]
    }
}

resource "azurerm_role_assignment" "acr_acl" {
    count = var.acr == null ? 0: length(var.acr.acl_group_object_ids)
    scope = join("", azurerm_resource_group.acr_rg.*.id)
    role_definition_name = "Reader"
    principal_id = var.acr.acl_group_object_ids[count.index]
}

resource "azurerm_role_assignment" "acr_pull" {
    count = var.acr == null ? 0 : length(var.acr.acr_pull_spn_object_ids)
    scope = join("", azurerm_resource_group.acr_rg.*.id)
    role_definition_name = "AcrPull"
    principal_id = var.acr.acr_pull_spn_object_ids[count. index]
}

resource "azurerm_role_assignment" "acr_push" {
    count = var.acr == null? 0:1
    scope = join("", azurerm_resource_group.acr_rg.*.id)
    role_definition_name = "AcrPush"
    principal_id = var.acr.acr_spn_object_id
}

resource "azurerm_role_assignment" "acr_delete" {
    count = var.acr == null ?0:1
    scope = join("", azurerm_resource_group.acr_rg.*.id)
    role_definition_name = "AcrDelete"
    principal_id = var.acr.acr_spn_object_id
}
# Managed System Identity

## Create MSI

resource "azurerm_user_assigned_identity" "dns_zone_msi" {
    count = var.dns_zone_writer_info == null ? 0: 1

    resource_group_name = azurerm_resource_group.aks_rg.name
    location = var.region
    name = var.dns_zone_writer_info.msi_name
}
## Assign permissions used to managed DNS Entries
resource "azurerm_role_assignment" "dns_zome_rbac_contributor" {
    count = var.dns_zone_writer_info == null ?0: 1
    scope = var.dns_zone_writer_info.dns_resource_group_id
    role_definition_name = "Private DNS Zone Contributor"
    principal_id = azurerm_user_assigned_identity.dns_zone_msi[0].principal_id
}


# Needs to be replaced by a least privilege role
resource "azurerm_role_assignment" "law_contributor_tf_spn" {
    count = var.assign_central_law_role == false ?0: 1
    scope = lookup(local.central_law, var.tenant)
    role_definition_name = "Log Analytics Contributor"
    principal_id = var.tf_spn.object_id
}
# Needs to be replaced by a least privilege role
resource "azurerm_role_assignment" "law_contributor_aks_spn" {
    count = var.assign_central_law_role == false ? 0 : 1
    scope = lookup(local.central_law, var.tenant)
    role_definition_name = "Log Analytics Contributor"
    principal_id = var.aks_spn_object_id == null ? azurerm_user_assigned_identity.aks_msi[0].principal_id : var.aks_spn_object_id
}