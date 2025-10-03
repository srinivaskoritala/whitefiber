#!/bin/bash

# AI HPC Cluster Remote Deployment Script
# This script deploys OpenStack + OVN + OVS on target infrastructure
# Controller: ubuntu@se-c1-18-cpu (100.113.52.2)
# GPU Nodes: root@95.134.198.146, root@95.134.198.157

set -e

# Configuration
CONTROLLER_IP="100.113.52.2"
CONTROLLER_USER="ubuntu"
GPU_NODE_1="95.134.198.146"
GPU_NODE_2="95.134.198.157"
GPU_USER="root"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

error() {
    echo -e "${RED}[ERROR] $1${NC}"
    exit 1
}

warning() {
    echo -e "${YELLOW}[WARNING] $1${NC}"
}

info() {
    echo -e "${BLUE}[INFO] $1${NC}"
}

# Check SSH connectivity
check_ssh_connectivity() {
    log "Checking SSH connectivity to target nodes..."
    
    # Check controller
    if ! ssh -o ConnectTimeout=10 -o StrictHostKeyChecking=no $CONTROLLER_USER@$CONTROLLER_IP "echo 'Controller connection successful'" 2>/dev/null; then
        error "Cannot connect to controller node $CONTROLLER_USER@$CONTROLLER_IP"
    fi
    
    # Check GPU nodes
    if ! ssh -o ConnectTimeout=10 -o StrictHostKeyChecking=no $GPU_USER@$GPU_NODE_1 "echo 'GPU Node 1 connection successful'" 2>/dev/null; then
        error "Cannot connect to GPU node 1 $GPU_USER@$GPU_NODE_1"
    fi
    
    if ! ssh -o ConnectTimeout=10 -o StrictHostKeyChecking=no $GPU_USER@$GPU_NODE_2 "echo 'GPU Node 2 connection successful'" 2>/dev/null; then
        error "Cannot connect to GPU node 2 $GPU_USER@$GPU_NODE_2"
    fi
    
    log "SSH connectivity verified for all nodes."
}

# Install prerequisites on controller
install_controller_prerequisites() {
    log "Installing prerequisites on controller node..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << 'EOF'
        # Update system
        sudo apt-get update -y
        
        # Install Docker
        if ! command -v docker &> /dev/null; then
            curl -fsSL https://get.docker.com -o get-docker.sh
            sudo sh get-docker.sh
            sudo usermod -aG docker ubuntu
        fi
        
        # Install Python and pip
        sudo apt-get install -y python3 python3-pip python3-venv
        
        # Install Ansible
        sudo apt-get install -y ansible
        
        # Install Kolla-Ansible
        python3 -m venv kolla-env
        source kolla-env/bin/activate
        pip install kolla-ansible
        
        # Install OpenStack CLI
        pip install python-openstackclient python-neutronclient python-novaclient
        
        # Create kolla directory
        mkdir -p /home/ubuntu/kolla-deploy
        cd /home/ubuntu/kolla-deploy
        
        echo "Controller prerequisites installed successfully"
EOF
    
    log "Controller prerequisites installation completed."
}

# Install prerequisites on GPU nodes
install_gpu_prerequisites() {
    log "Installing prerequisites on GPU nodes..."
    
    # GPU Node 1
    ssh $GPU_USER@$GPU_NODE_1 << 'EOF'
        # Update system
        apt-get update -y
        
        # Install Docker
        if ! command -v docker &> /dev/null; then
            curl -fsSL https://get.docker.com -o get-docker.sh
            sh get-docker.sh
        fi
        
        # Install Open vSwitch
        apt-get install -y openvswitch-switch openvswitch-common
        
        # Install NVIDIA drivers (if GPU present)
        if lspci | grep -i nvidia; then
            apt-get install -y nvidia-driver-470 nvidia-cuda-toolkit
        fi
        
        # Start OVS
        systemctl enable openvswitch-switch
        systemctl start openvswitch-switch
        
        echo "GPU Node 1 prerequisites installed successfully"
EOF
    
    # GPU Node 2
    ssh $GPU_USER@$GPU_NODE_2 << 'EOF'
        # Update system
        apt-get update -y
        
        # Install Docker
        if ! command -v docker &> /dev/null; then
            curl -fsSL https://get.docker.com -o get-docker.sh
            sh get-docker.sh
        fi
        
        # Install Open vSwitch
        apt-get install -y openvswitch-switch openvswitch-common
        
        # Install NVIDIA drivers (if GPU present)
        if lspci | grep -i nvidia; then
            apt-get install -y nvidia-driver-470 nvidia-cuda-toolkit
        fi
        
        # Start OVS
        systemctl enable openvswitch-switch
        systemctl start openvswitch-switch
        
        echo "GPU Node 2 prerequisites installed successfully"
EOF
    
    log "GPU nodes prerequisites installation completed."
}

# Copy configuration files to controller
copy_config_files() {
    log "Copying configuration files to controller..."
    
    # Create temporary directory for config files
    mkdir -p /tmp/kolla-config
    
    # Copy globals.yml
    cat > /tmp/kolla-config/globals.yml << 'EOF'
# Kolla Global Configuration for AI HPC Cluster
kolla_base_distro: "ubuntu"
kolla_install_type: "binary"
openstack_release: "2025.1"
openstack_tag_suffix: "ubuntu-noble"

# Network Configuration
network_interface: "eth0"
kolla_internal_vip_address: "100.113.52.2"
kolla_external_vip_address: "100.113.52.2"
kolla_external_vip_interface: "eth0"

# Controller Configuration
controller_name: "se-c1-18-cpu"
controller_address: "100.113.52.2"

# OVN Configuration
enable_ovn: true
ovn_nb_connection: "tcp://100.113.52.2:6641"
ovn_sb_connection: "tcp://100.113.52.2:6642"

# Neutron Configuration
neutron_plugin_agent: "ovn"
neutron_type_drivers: "flat,vlan,vxlan,geneve"
neutron_tenant_network_types: "vlan,vxlan,geneve"
neutron_mechanism_drivers: "ovn"

# GPU Support
enable_nova_gpu: true
enable_cinder_gpu: true

# Storage Configuration
enable_cinder: true
enable_cinder_backup: false
enable_cinder_backend_lvm: true

# Database Configuration
database_type: "mysql"
enable_mariadb: true

# Message Queue
enable_rabbitmq: true

# Monitoring
enable_prometheus: true
enable_grafana: true

# Security
enable_keystone: true
enable_haproxy: true
enable_keepalived: true

# Additional Services
enable_heat: true
enable_magnum: true
enable_octavia: true
enable_fwaas: true
enable_qos: true
enable_trunk: true
enable_segmentation_id: true
enable_port_security: true
enable_dns_integration: true
enable_ovn_metadata_agent: true
enable_ovn_dhcp_agent: true
enable_ovn_l3_agent: true

# Performance Tuning for HPC
nova_cpu_allocation_ratio: 1.0
nova_ram_allocation_ratio: 1.0
nova_disk_allocation_ratio: 1.0
nova_max_instances_per_host: 50

# Logging
logging_debug: true
logging_verbose: true
EOF

    # Copy inventory file
    cat > /tmp/kolla-config/multinode << 'EOF'
[all:vars]
ansible_user=ubuntu
ansible_ssh_private_key_file=~/.ssh/id_rsa
ansible_ssh_common_args='-o StrictHostKeyChecking=no'

# Controller Node
[control]
se-c1-18-cpu ansible_host=100.113.52.2 ansible_user=ubuntu

# Compute Nodes with GPU Support
[compute]
gpu-node-1 ansible_host=95.134.198.146 ansible_user=root
gpu-node-2 ansible_host=95.134.198.157 ansible_user=root

# Network Nodes (using controller for now)
[network]
se-c1-18-cpu ansible_host=100.113.52.2 ansible_user=ubuntu

# Storage Nodes (using controller for now)
[storage]
se-c1-18-cpu ansible_host=100.113.52.2 ansible_user=ubuntu

# Monitoring Nodes (using controller for now)
[monitoring]
se-c1-18-cpu ansible_host=100.113.52.2 ansible_user=ubuntu

# OVN Control Plane (on controller)
[ovn-control]
se-c1-18-cpu ansible_host=100.113.52.2 ansible_user=ubuntu

# OVN Compute Nodes
[ovn-compute]
gpu-node-1 ansible_host=95.134.198.146 ansible_user=root
gpu-node-2 ansible_host=95.134.198.157 ansible_user=root

# Groups for specific services
[keystone:children]
control

[glance:children]
control

[nova:children]
control
compute

[neutron:children]
control
network
compute

[ovn:children]
ovn-control
ovn-compute

[cinder:children]
control
storage

[heat:children]
control

[magnum:children]
control

[octavia:children]
control

[prometheus:children]
monitoring

[grafana:children]
monitoring
EOF

    # Copy files to controller
    scp /tmp/kolla-config/globals.yml $CONTROLLER_USER@$CONTROLLER_IP:/home/ubuntu/kolla-deploy/
    scp /tmp/kolla-config/multinode $CONTROLLER_USER@$CONTROLLER_IP:/home/ubuntu/kolla-deploy/
    
    # Cleanup
    rm -rf /tmp/kolla-config
    
    log "Configuration files copied to controller."
}

# Deploy OpenStack with Kolla
deploy_openstack() {
    log "Deploying OpenStack with Kolla on controller..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << 'EOF'
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        
        # Generate passwords
        kolla-genpwd
        
        # Bootstrap servers
        kolla-ansible bootstrap-servers -i multinode
        
        # Pre-checks
        kolla-ansible prechecks -i multinode
        
        # Deploy OpenStack
        kolla-ansible deploy -i multinode
        
        echo "OpenStack deployment completed"
EOF
    
    log "OpenStack deployment completed."
}

# Configure OpenStack services
configure_openstack() {
    log "Configuring OpenStack services..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << 'EOF'
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Create AI HPC project
        openstack project create --description "AI HPC Cluster Project" ai-hpc-cluster
        
        # Create AI HPC user
        openstack user create --project ai-hpc-cluster --password password ai-hpc-user
        
        # Assign admin role to user
        openstack role add --project ai-hpc-cluster --user ai-hpc-user admin
        
        # Create external network
        openstack network create --external --provider-physical-network physnet1 --provider-network-type flat external
        
        # Create external subnet
        openstack subnet create --network external --subnet-range 100.113.52.0/24 --gateway 100.113.52.1 --allocation-pool start=100.113.52.10,end=100.113.52.200 --dns-nameserver 8.8.8.8 external-subnet
        
        # Create internal network
        openstack network create --provider-network-type geneve internal
        
        # Create internal subnet
        openstack subnet create --network internal --subnet-range 192.168.100.0/24 --gateway 192.168.100.1 --dns-nameserver 8.8.8.8 internal-subnet
        
        # Create router
        openstack router create ai-hpc-router
        
        # Add internal interface to router
        openstack router add subnet ai-hpc-router internal-subnet
        
        # Set external gateway
        openstack router set --external-gateway external ai-hpc-router
        
        # Create security group for HPC
        openstack security group create --description "HPC Security Group" hpc-sg
        
        # Add rules to security group
        openstack security group rule create --protocol tcp --dst-port 22 hpc-sg
        openstack security group rule create --protocol tcp --dst-port 80 hpc-sg
        openstack security group rule create --protocol tcp --dst-port 443 hpc-sg
        openstack security group rule create --protocol tcp --dst-port 8080 hpc-sg
        openstack security group rule create --protocol tcp --dst-port 9000 hpc-sg
        openstack security group rule create --protocol tcp --dst-port 9090 hpc-sg
        openstack security group rule create --protocol tcp --dst-port 3000 hpc-sg
        openstack security group rule create --protocol icmp hpc-sg
        
        # Create keypair
        openstack keypair create --public-key ~/.ssh/id_rsa.pub ai-hpc-keypair
        
        echo "OpenStack configuration completed"
EOF
    
    log "OpenStack configuration completed."
}

# Upload images
upload_images() {
    log "Uploading images..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << 'EOF'
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Download Ubuntu 22.04 image if not exists
        if [ ! -f ubuntu-22.04-server-cloudimg-amd64.img ]; then
            wget https://cloud-images.ubuntu.com/releases/22.04/release/ubuntu-22.04-server-cloudimg-amd64.img
        fi
        
        # Upload Ubuntu image
        openstack image create --file ubuntu-22.04-server-cloudimg-amd64.img --disk-format qcow2 --container-format bare --public ubuntu-22.04
        
        echo "Images uploaded successfully"
EOF
    
    log "Image upload completed."
}

# Create flavors
create_flavors() {
    log "Creating flavors..."
    
    ssh $CONTROLLER_USER@$CONTROLLER_IP << 'EOF'
        cd /home/ubuntu/kolla-deploy
        source kolla-env/bin/activate
        source /etc/kolla/admin-openrc.sh
        
        # Create HPC flavors
        openstack flavor create --ram 4096 --disk 40 --vcpus 2 --public hpc-small
        openstack flavor create --ram 8192 --disk 80 --vcpus 4 --public hpc-medium
        openstack flavor create --ram 16384 --disk 160 --vcpus 8 --public hpc-large
        openstack flavor create --ram 32768 --disk 320 --vcpus 16 --public hpc-xlarge
        
        # Create GPU flavors
        openstack flavor create --ram 16384 --disk 160 --vcpus 8 --public gpu-small
        openstack flavor create --ram 32768 --disk 320 --vcpus 16 --public gpu-medium
        openstack flavor create --ram 65536 --disk 640 --vcpus 32 --public gpu-large
        
        echo "Flavors created successfully"
EOF
    
    log "Flavor creation completed."
}

# Display access information
display_access_info() {
    log "Displaying access information..."
    
    echo ""
    echo "=========================================="
    echo "AI HPC Cluster Deployment Complete!"
    echo "=========================================="
    echo ""
    echo "Horizon Dashboard URL: http://$CONTROLLER_IP"
    echo "Username: admin"
    echo "Password: password"
    echo ""
    echo "Project: ai-hpc-cluster"
    echo "User: ai-hpc-user"
    echo "Password: password"
    echo ""
    echo "SSH Access:"
    echo "Controller: ssh $CONTROLLER_USER@$CONTROLLER_IP"
    echo "GPU Node 1: ssh $GPU_USER@$GPU_NODE_1"
    echo "GPU Node 2: ssh $GPU_USER@$GPU_NODE_2"
    echo ""
    echo "OpenStack CLI Commands:"
    echo "ssh $CONTROLLER_USER@$CONTROLLER_IP"
    echo "cd /home/ubuntu/kolla-deploy"
    echo "source kolla-env/bin/activate"
    echo "source /etc/kolla/admin-openrc.sh"
    echo "openstack server list"
    echo ""
    echo "=========================================="
}

# Main execution
main() {
    log "Starting AI HPC Cluster remote deployment..."
    
    check_ssh_connectivity
    install_controller_prerequisites
    install_gpu_prerequisites
    copy_config_files
    deploy_openstack
    configure_openstack
    upload_images
    create_flavors
    display_access_info
    
    log "AI HPC Cluster deployment completed successfully!"
}

# Run main function
main "$@"





