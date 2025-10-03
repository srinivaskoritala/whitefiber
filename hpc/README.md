# AI HPC Cluster Setup Guide
# OpenStack + OVN + OVS with Horizon UI

## Overview

This guide will help you set up an AI HPC cluster using OpenStack with OVN and OVS networking, similar to the dashboard shown in your image. The cluster will include:

- **Controller Node**: ubuntu@se-c1-18-cpu (100.113.52.2)
- **GPU Compute Nodes**: root@95.134.198.146, root@95.134.198.157
- **Horizon Dashboard**: Web-based OpenStack management interface
- **OVN Networking**: Advanced virtual networking with OVS

## Prerequisites

### Required Software
- Docker
- Ansible
- Kolla-Ansible
- OpenStack CLI tools
- SSH access to all nodes

### Network Requirements
- Controller accessible at 100.113.52.2
- GPU nodes accessible at 95.134.198.146 and 95.134.198.157
- External network connectivity
- Internal network for VM communication

## Quick Start

### 1. Deploy the Complete Cluster

```bash
# Run the main deployment script
cd /Users/srini/ws/whitefiber/hpc
./deploy-ai-hpc-cluster.sh
```

This script will:
- Deploy OpenStack with Kolla
- Configure OVN networking
- Set up Horizon dashboard
- Create networks, security groups, and flavors
- Launch initial instances

### 2. Access Horizon Dashboard

After deployment, access the Horizon UI:

**URL**: http://100.113.52.2
**Username**: admin
**Password**: password
**Project**: ai-hpc-cluster

### 3. Create Instances via Horizon

1. **Login to Horizon**
   - Navigate to http://100.113.52.2
   - Use credentials: admin/password
   - Select project: ai-hpc-cluster

2. **Create Instance**
   - Go to Compute → Instances
   - Click "Launch Instance"
   - Configure:
     - **Name**: hpc-instance-1
     - **Flavor**: hpc-medium (8 vCPU, 8GB RAM)
     - **Image**: ubuntu-22.04
     - **Network**: internal
     - **Security Group**: hpc-sg
     - **Key Pair**: ai-hpc-keypair

3. **Launch Instance**
   - Click "Launch Instance"
   - Wait for instance to become active
   - Note the IP address

### 4. Create GPU Instances

For GPU-enabled instances:

1. **Launch Instance**
   - Go to Compute → Instances
   - Click "Launch Instance"
   - Configure:
     - **Name**: gpu-instance-1
     - **Flavor**: gpu-medium (16 vCPU, 32GB RAM)
     - **Image**: ubuntu-22.04
     - **Network**: internal
     - **Security Group**: hpc-sg
     - **Key Pair**: ai-hpc-keypair

2. **Verify GPU Access**
   - SSH into the instance
   - Run `nvidia-smi` to verify GPU availability

## Instance Management

### Using the Instance Creation Script

```bash
# Run the instance management script
./create-instances.sh
```

This provides a menu-driven interface for:
- Creating instances via CLI
- Creating instances via Heat templates
- Assigning floating IPs
- Displaying instance information
- Accessing Horizon UI

### Available Flavors

| Flavor | vCPUs | RAM | Disk | Use Case |
|--------|-------|-----|------|----------|
| hpc-small | 2 | 4GB | 40GB | Small workloads |
| hpc-medium | 4 | 8GB | 80GB | Medium workloads |
| hpc-large | 8 | 16GB | 160GB | Large workloads |
| hpc-xlarge | 16 | 32GB | 320GB | Extra large workloads |
| gpu-small | 8 | 16GB | 160GB | Small GPU workloads |
| gpu-medium | 16 | 32GB | 320GB | Medium GPU workloads |
| gpu-large | 32 | 64GB | 640GB | Large GPU workloads |

### Available Images

- **ubuntu-22.04**: Ubuntu 22.04 LTS with cloud-init
- **centos-8**: CentOS 8 with cloud-init

## Network Configuration

### Networks

1. **External Network**
   - **Name**: external
   - **Type**: Flat
   - **Subnet**: 100.113.52.0/24
   - **Gateway**: 100.113.52.1
   - **DHCP Range**: 100.113.52.10-100.113.52.200

2. **Internal Network**
   - **Name**: internal
   - **Type**: Geneve (OVN)
   - **Subnet**: 192.168.100.0/24
   - **Gateway**: 192.168.100.1

### Security Groups

**hpc-sg** includes rules for:
- SSH (port 22)
- HTTP (port 80)
- HTTPS (port 443)
- Custom ports (8080, 9000, 9090, 3000)
- ICMP (ping)

## Monitoring and Management

### Horizon Dashboard Features

The Horizon dashboard provides:

1. **Compute Overview**
   - Instance management
   - Flavor management
   - Image management
   - Key pair management

2. **Network Management**
   - Network topology
   - Security groups
   - Floating IPs
   - Routers

3. **Volume Management**
   - Volume creation and attachment
   - Volume snapshots
   - Volume backups

4. **Monitoring**
   - Resource usage
   - Instance metrics
   - Network statistics

### CLI Management

```bash
# Source OpenStack credentials
source /etc/kolla/admin-openrc.sh

# List instances
openstack server list

# List networks
openstack network list

# List flavors
openstack flavor list

# List images
openstack image list

# Create instance
openstack server create \
    --flavor hpc-medium \
    --image ubuntu-22.04 \
    --network internal \
    --security-group hpc-sg \
    --key-name ai-hpc-keypair \
    --name my-instance \
    my-instance
```

## Troubleshooting

### Common Issues

1. **Instance Creation Fails**
   - Check available resources
   - Verify network configuration
   - Check security group rules

2. **Network Connectivity Issues**
   - Verify OVN configuration
   - Check router configuration
   - Verify security group rules

3. **GPU Not Available**
   - Check GPU node configuration
   - Verify NVIDIA drivers
   - Check flavor configuration

### Log Locations

- **OpenStack Logs**: /var/log/kolla/
- **OVN Logs**: /var/log/ovn/
- **Neutron Logs**: /var/log/neutron/
- **Nova Logs**: /var/log/nova/

### Useful Commands

```bash
# Check OpenStack services
kolla-ansible service status -i inventory/multinode

# Restart OpenStack services
kolla-ansible service restart -i inventory/multinode

# Check OVN status
ovn-nbctl show
ovn-sbctl show

# Check instance status
openstack server show <instance-name>
```

## Advanced Configuration

### Custom Images

To create custom images with AI/ML software:

1. **Launch Base Instance**
2. **Install Software**
   - Docker
   - NVIDIA drivers
   - Python packages
   - AI/ML frameworks
3. **Create Snapshot**
4. **Upload as Image**

### Scaling the Cluster

To add more compute nodes:

1. **Add Node to Inventory**
2. **Bootstrap New Node**
3. **Deploy Services**
4. **Verify Integration**

### Performance Tuning

For optimal HPC performance:

1. **CPU Pinning**
2. **NUMA Awareness**
3. **SR-IOV Configuration**
4. **Network Optimization**

## Security Considerations

1. **Change Default Passwords**
2. **Configure Firewall Rules**
3. **Enable SSL/TLS**
4. **Regular Security Updates**
5. **Access Control**

## Support and Documentation

- **OpenStack Documentation**: https://docs.openstack.org/
- **OVN Documentation**: https://ovn.org/
- **Kolla Documentation**: https://docs.openstack.org/kolla/
- **Horizon Documentation**: https://docs.openstack.org/horizon/

## Next Steps

After setting up the basic cluster:

1. **Deploy AI/ML Workloads**
2. **Configure Monitoring**
3. **Set Up Backup Strategy**
4. **Implement Security Policies**
5. **Plan for Scaling**

---

**Note**: This setup creates a production-ready AI HPC cluster similar to the OpenStack dashboard shown in your image. The instances will appear in the Horizon UI with resource allocations and usage statistics as displayed in your reference image.





