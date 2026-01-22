# VM Reimage Ansible Role

This Ansible role automates the VM OS reimage process in vSphere environment.

## Overview

The role performs the following workflow:
1. **Pre-check**: Validates required inputs (VM name, target OS version, etc.)
2. **Add PXE Adapter**: Adds a new network adapter to the VM with PXE VLAN assignment
3. **Configure Boot Order**: Configures VM to boot from PXE NIC instead of OS disk
4. **Infoblox Integration**: Adds the MAC address to Infoblox DHCP filter based on OS version
5. **Reboot**: Powers on the VM to start PXE boot process

## Requirements

- Ansible >= 2.9
- Python >= 3.6
- Ansible collections:
  - `community.vmware`
- Access to vCenter Server
- Access to Infoblox API

## Role Variables

### Required Variables

- `vm_name`: Name of the VM to reimage
- `target_os_version`: Target OS version (e.g., "rhel-8", "ubuntu-20.04")
- `vcenter_hostname`: vCenter Server hostname/IP
- `vcenter_username`: vCenter username
- `vcenter_password`: vCenter password
- `pxe_network_name`: Name of the PXE network/VLAN in vSphere

### Optional Variables

- `validate_certs`: Validate SSL certificates (default: false)
- `pxe_adapter_type`: Network adapter type (default: "vmxnet3")
- `pxe_mac_address`: Specific MAC address for PXE adapter (optional, auto-generated if not provided)
- `infoblox_hostname`: Infoblox server hostname/IP
- `infoblox_username`: Infoblox username
- `infoblox_password`: Infoblox password
- `infoblox_validate_certs`: Validate Infoblox SSL certificates (default: false)

## Usage

### Basic Example

```yaml
---
- hosts: localhost
  gather_facts: false
  roles:
    - vm_reimage
  vars:
    vm_name: "test-vm-01"
    target_os_version: "rhel-8"
    vcenter_hostname: "vcenter.example.com"
    vcenter_username: "administrator@vsphere.local"
    vcenter_password: "password"
    pxe_network_name: "PXE-VLAN"
    infoblox_hostname: "infoblox.example.com"
    infoblox_username: "admin"
    infoblox_password: "password"
```

### Advanced Example with Custom Settings

```yaml
---
- hosts: localhost
  gather_facts: false
  roles:
    - vm_reimage
  vars:
    vm_name: "prod-vm-01"
    target_os_version: "ubuntu-22.04"
    vcenter_hostname: "vcenter.example.com"
    vcenter_username: "administrator@vsphere.local"
    vcenter_password: "{{ vault_vcenter_password }}"
    validate_certs: true
    pxe_network_name: "PXE-Network"
    pxe_adapter_type: "vmxnet3"
    pxe_mac_address: "00:50:56:00:00:01"
    infoblox_hostname: "infoblox.example.com"
    infoblox_username: "admin"
    infoblox_password: "{{ vault_infoblox_password }}"
    infoblox_validate_certs: true
```

## OS Version Mapping

The role includes default mappings for common OS versions to Infoblox DHCP filter names:

- `rhel-8` → `rhel8-pxe-filter`
- `rhel-9` → `rhel9-pxe-filter`
- `ubuntu-20.04` → `ubuntu2004-pxe-filter`
- `ubuntu-22.04` → `ubuntu2204-pxe-filter`
- `windows-2022` → `windows2022-pxe-filter`
- `windows-2019` → `windows2019-pxe-filter`

You can override these mappings by setting `os_version_mapping` variable.

## Error Handling

The role includes comprehensive error handling:
- Input validation in `precheck.yml`
- VM existence checks
- Network adapter existence checks
- Infoblox API error handling
- Detailed error messages for troubleshooting

## Logging

The role provides detailed logging at each step:
- Pre-check completion
- Network adapter addition with MAC address
- Boot configuration changes
- Infoblox MAC address registration
- VM reboot initiation

## Dependencies

None

## License

Proprietary

## Author Information

VM Automation Team
