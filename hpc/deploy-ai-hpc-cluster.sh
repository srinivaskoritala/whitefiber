#!/bin/bash

# AI HPC Cluster Deployment Script
# OpenStack + OVN + OVS with Horizon UI

set -e

# Configuration
CONTROLLER_IP="100.113.52.2"
GPU_NODE_1="95.134.198.146"
GPU_NODE_2="95.134.198.157"
ADMIN_USER="admin"
ADMIN_PASSWORD="password"
PROJECT_NAME="ai-hpc-cluster"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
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

# Check prerequisites
check_prerequisites() {
    log "Checking prerequisites..."
    
    # Check if kolla-ansible is installed
    if ! command -v kolla-ansible &> /dev/null; then
        error "kolla-ansible is not installed. Please install it first."
    fi
    
    # Check if ansible is installed
    if ! command -v ansible &> /dev/null; then
        error "ansible is not installed. Please install it first."
    fi
    
    # Check if docker is installed
    if ! command -v docker &> /dev/null; then
        error "docker is not installed. Please install it first."
    fi
    
    log "Prerequisites check completed."
}

# Deploy OpenStack with Kolla
deploy_openstack() {
    log "Starting OpenStack deployment with Kolla..."
    
    # Generate passwords
    log "Generating passwords..."
    kolla-genpwd
    
    # Bootstrap servers
    log "Bootstrapping servers..."
    kolla-ansible bootstrap-servers -i inventory/multinode
    
    # Pre-checks
    log "Running pre-checks..."
    kolla-ansible prechecks -i inventory/multinode
    
    # Deploy OpenStack
    log "Deploying OpenStack services..."
    kolla-ansible deploy -i inventory/multinode
    
    log "OpenStack deployment completed."
}

# Configure OpenStack services
configure_openstack() {
    log "Configuring OpenStack services..."
    
    # Source admin credentials
    source /etc/kolla/admin-openrc.sh
    
    # Create AI HPC project
    log "Creating AI HPC project..."
    openstack project create --description "AI HPC Cluster Project" $PROJECT_NAME
    
    # Create AI HPC user
    log "Creating AI HPC user..."
    openstack user create --project $PROJECT_NAME --password $ADMIN_PASSWORD ai-hpc-user
    
    # Assign admin role to user
    log "Assigning admin role to user..."
    openstack role add --project $PROJECT_NAME --user ai-hpc-user admin
    
    # Create external network
    log "Creating external network..."
    openstack network create --external --provider-physical-network physnet1 --provider-network-type flat external
    
    # Create external subnet
    log "Creating external subnet..."
    openstack subnet create --network external --subnet-range 100.113.52.0/24 --gateway 100.113.52.1 --allocation-pool start=100.113.52.10,end=100.113.52.200 --dns-nameserver 8.8.8.8 external-subnet
    
    # Create internal network
    log "Creating internal network..."
    openstack network create --provider-network-type geneve internal
    
    # Create internal subnet
    log "Creating internal subnet..."
    openstack subnet create --network internal --subnet-range 192.168.100.0/24 --gateway 192.168.100.1 --dns-nameserver 8.8.8.8 internal-subnet
    
    # Create router
    log "Creating router..."
    openstack router create ai-hpc-router
    
    # Add internal interface to router
    log "Adding internal interface to router..."
    openstack router add subnet ai-hpc-router internal-subnet
    
    # Set external gateway
    log "Setting external gateway..."
    openstack router set --external-gateway external ai-hpc-router
    
    # Create security group for HPC
    log "Creating HPC security group..."
    openstack security group create --description "HPC Security Group" hpc-sg
    
    # Add rules to security group
    log "Adding security group rules..."
    openstack security group rule create --protocol tcp --dst-port 22 hpc-sg
    openstack security group rule create --protocol tcp --dst-port 80 hpc-sg
    openstack security group rule create --protocol tcp --dst-port 443 hpc-sg
    openstack security group rule create --protocol tcp --dst-port 8080 hpc-sg
    openstack security group rule create --protocol tcp --dst-port 9000 hpc-sg
    openstack security group rule create --protocol tcp --dst-port 9090 hpc-sg
    openstack security group rule create --protocol tcp --dst-port 3000 hpc-sg
    openstack security group rule create --protocol icmp hpc-sg
    
    # Create keypair
    log "Creating keypair..."
    openstack keypair create --public-key ~/.ssh/id_rsa.pub ai-hpc-keypair
    
    log "OpenStack configuration completed."
}

# Upload images
upload_images() {
    log "Uploading images..."
    
    # Source admin credentials
    source /etc/kolla/admin-openrc.sh
    
    # Download Ubuntu 22.04 image if not exists
    if [ ! -f ubuntu-22.04-server-cloudimg-amd64.img ]; then
        log "Downloading Ubuntu 22.04 image..."
        wget https://cloud-images.ubuntu.com/releases/22.04/release/ubuntu-22.04-server-cloudimg-amd64.img
    fi
    
    # Upload Ubuntu image
    log "Uploading Ubuntu image..."
    openstack image create --file ubuntu-22.04-server-cloudimg-amd64.img --disk-format qcow2 --container-format bare --public ubuntu-22.04
    
    # Download CentOS 8 image if not exists
    if [ ! -f CentOS-8-GenericCloud-8.4.2105.x86_64.qcow2 ]; then
        log "Downloading CentOS 8 image..."
        wget https://cloud.centos.org/centos/8/x86_64/images/CentOS-8-GenericCloud-8.4.2105.x86_64.qcow2
    fi
    
    # Upload CentOS image
    log "Uploading CentOS image..."
    openstack image create --file CentOS-8-GenericCloud-8.4.2105.x86_64.qcow2 --disk-format qcow2 --container-format bare --public centos-8
    
    log "Image upload completed."
}

# Create flavors
create_flavors() {
    log "Creating flavors..."
    
    # Source admin credentials
    source /etc/kolla/admin-openrc.sh
    
    # Create HPC flavors
    log "Creating HPC flavors..."
    openstack flavor create --ram 4096 --disk 40 --vcpus 2 --public hpc-small
    openstack flavor create --ram 8192 --disk 80 --vcpus 4 --public hpc-medium
    openstack flavor create --ram 16384 --disk 160 --vcpus 8 --public hpc-large
    openstack flavor create --ram 32768 --disk 320 --vcpus 16 --public hpc-xlarge
    
    # Create GPU flavors
    log "Creating GPU flavors..."
    openstack flavor create --ram 16384 --disk 160 --vcpus 8 --public gpu-small
    openstack flavor create --ram 32768 --disk 320 --vcpus 16 --public gpu-medium
    openstack flavor create --ram 65536 --disk 640 --vcpus 32 --public gpu-large
    
    log "Flavor creation completed."
}

# Create instance templates
create_instance_templates() {
    log "Creating instance templates..."
    
    # Source admin credentials
    source /etc/kolla/admin-openrc.sh
    
    # Create HPC instance template
    log "Creating HPC instance template..."
    cat > hpc-instance-template.yaml << EOF
heat_template_version: 2018-08-31

description: AI HPC Instance Template

parameters:
  instance_name:
    type: string
    default: hpc-instance
  flavor:
    type: string
    default: hpc-medium
  image:
    type: string
    default: ubuntu-22.04
  network:
    type: string
    default: internal
  security_group:
    type: string
    default: hpc-sg
  keypair:
    type: string
    default: ai-hpc-keypair

resources:
  hpc_instance:
    type: OS::Nova::Server
    properties:
      name: {get_param: instance_name}
      flavor: {get_param: flavor}
      image: {get_param: image}
      networks:
        - network: {get_param: network}
      security_groups:
        - {get_param: security_group}
      key_name: {get_param: keypair}
      user_data: |
        #cloud-config
        packages:
          - python3
          - python3-pip
          - git
          - curl
          - wget
          - htop
          - vim
        runcmd:
          - echo "HPC instance ready" > /tmp/hpc-ready.txt

outputs:
  instance_ip:
    description: Instance IP address
    value: {get_attr: [hpc_instance, networks, internal, 0]}
  instance_id:
    description: Instance ID
    value: {get_resource: hpc_instance}
EOF
    
    # Create GPU instance template
    log "Creating GPU instance template..."
    cat > gpu-instance-template.yaml << EOF
heat_template_version: 2018-08-31

description: AI GPU Instance Template

parameters:
  instance_name:
    type: string
    default: gpu-instance
  flavor:
    type: string
    default: gpu-medium
  image:
    type: string
    default: ubuntu-22.04
  network:
    type: string
    default: internal
  security_group:
    type: string
    default: hpc-sg
  keypair:
    type: string
    default: ai-hpc-keypair

resources:
  gpu_instance:
    type: OS::Nova::Server
    properties:
      name: {get_param: instance_name}
      flavor: {get_param: flavor}
      image: {get_param: image}
      networks:
        - network: {get_param: network}
      security_groups:
        - {get_param: security_group}
      key_name: {get_param: keypair}
      user_data: |
        #cloud-config
        packages:
          - python3
          - python3-pip
          - git
          - curl
          - wget
          - htop
          - vim
          - nvidia-driver-470
          - nvidia-cuda-toolkit
        runcmd:
          - echo "GPU instance ready" > /tmp/gpu-ready.txt
          - nvidia-smi

outputs:
  instance_ip:
    description: Instance IP address
    value: {get_attr: [gpu_instance, networks, internal, 0]}
  instance_id:
    description: Instance ID
    value: {get_resource: gpu_instance}
EOF
    
    log "Instance templates created."
}

# Launch instances
launch_instances() {
    log "Launching instances..."
    
    # Source admin credentials
    source /etc/kolla/admin-openrc.sh
    
    # Launch HPC instances
    log "Launching HPC instances..."
    openstack stack create --template hpc-instance-template.yaml --parameter instance_name=hpc-node-1 --parameter flavor=hpc-medium hpc-stack-1
    openstack stack create --template hpc-instance-template.yaml --parameter instance_name=hpc-node-2 --parameter flavor=hpc-large hpc-stack-2
    
    # Launch GPU instances
    log "Launching GPU instances..."
    openstack stack create --template gpu-instance-template.yaml --parameter instance_name=gpu-node-1 --parameter flavor=gpu-medium gpu-stack-1
    openstack stack create --template gpu-instance-template.yaml --parameter instance_name=gpu-node-2 --parameter flavor=gpu-large gpu-stack-2
    
    log "Instances launched successfully."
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
    echo "Username: $ADMIN_USER"
    echo "Password: $ADMIN_PASSWORD"
    echo ""
    echo "Project: $PROJECT_NAME"
    echo "User: ai-hpc-user"
    echo "Password: $ADMIN_PASSWORD"
    echo ""
    echo "SSH Access:"
    echo "Controller: ssh ubuntu@$CONTROLLER_IP"
    echo "GPU Node 1: ssh root@$GPU_NODE_1"
    echo "GPU Node 2: ssh root@$GPU_NODE_2"
    echo ""
    echo "Instance Status:"
    openstack server list
    echo ""
    echo "Network Status:"
    openstack network list
    echo ""
    echo "=========================================="
}

# Main execution
main() {
    log "Starting AI HPC Cluster deployment..."
    
    check_prerequisites
    deploy_openstack
    configure_openstack
    upload_images
    create_flavors
    create_instance_templates
    launch_instances
    display_access_info
    
    log "AI HPC Cluster deployment completed successfully!"
}

# Run main function
main "$@"





