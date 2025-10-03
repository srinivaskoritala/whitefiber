#!/bin/bash

# Quick Instance Creation Script for AI HPC Cluster
# This script creates instances via OpenStack CLI and Horizon UI

set -e

# Configuration
CONTROLLER_IP="100.113.52.2"
ADMIN_USER="admin"
ADMIN_PASSWORD="password"
PROJECT_NAME="ai-hpc-cluster"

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

# Source OpenStack credentials
source_openstack() {
    log "Sourcing OpenStack credentials..."
    source /etc/kolla/admin-openrc.sh
}

# Create instances via CLI
create_instances_cli() {
    log "Creating instances via OpenStack CLI..."
    
    source_openstack
    
    # Create HPC instances
    log "Creating HPC instances..."
    
    # HPC Node 1 - Small
    openstack server create \
        --flavor hpc-small \
        --image ubuntu-22.04 \
        --network internal \
        --security-group hpc-sg \
        --key-name ai-hpc-keypair \
        --name hpc-node-1 \
        --wait \
        hpc-node-1
    
    # HPC Node 2 - Medium
    openstack server create \
        --flavor hpc-medium \
        --image ubuntu-22.04 \
        --network internal \
        --security-group hpc-sg \
        --key-name ai-hpc-keypair \
        --name hpc-node-2 \
        --wait \
        hpc-node-2
    
    # HPC Node 3 - Large
    openstack server create \
        --flavor hpc-large \
        --image ubuntu-22.04 \
        --network internal \
        --security-group hpc-sg \
        --key-name ai-hpc-keypair \
        --name hpc-node-3 \
        --wait \
        hpc-node-3
    
    # GPU instances
    log "Creating GPU instances..."
    
    # GPU Node 1 - Medium
    openstack server create \
        --flavor gpu-medium \
        --image ubuntu-22.04 \
        --network internal \
        --security-group hpc-sg \
        --key-name ai-hpc-keypair \
        --name gpu-node-1 \
        --wait \
        gpu-node-1
    
    # GPU Node 2 - Large
    openstack server create \
        --flavor gpu-large \
        --image ubuntu-22.04 \
        --network internal \
        --security-group hpc-sg \
        --key-name ai-hpc-keypair \
        --name gpu-node-2 \
        --wait \
        gpu-node-2
    
    log "Instances created successfully via CLI."
}

# Create instances via Heat template
create_instances_heat() {
    log "Creating instances via Heat template..."
    
    source_openstack
    
    # Create HPC stack
    log "Creating HPC stack..."
    openstack stack create \
        --template hpc-instance-template.yaml \
        --parameter instance_name=hpc-heat-1 \
        --parameter flavor=hpc-medium \
        --wait \
        hpc-heat-stack
    
    # Create GPU stack
    log "Creating GPU stack..."
    openstack stack create \
        --template gpu-instance-template.yaml \
        --parameter instance_name=gpu-heat-1 \
        --parameter flavor=gpu-medium \
        --wait \
        gpu-heat-stack
    
    log "Heat stacks created successfully."
}

# Assign floating IPs
assign_floating_ips() {
    log "Assigning floating IPs..."
    
    source_openstack
    
    # Get list of instances
    instances=$(openstack server list --format value -c Name -c ID)
    
    while IFS= read -r line; do
        if [ -n "$line" ]; then
            name=$(echo $line | awk '{print $1}')
            id=$(echo $line | awk '{print $2}')
            
            log "Assigning floating IP to $name..."
            
            # Allocate floating IP
            floating_ip=$(openstack floating ip create external --format value -c floating_ip_address)
            
            # Associate floating IP
            openstack server add floating ip $id $floating_ip
            
            info "Instance $name now has floating IP: $floating_ip"
        fi
    done <<< "$instances"
    
    log "Floating IPs assigned successfully."
}

# Display instance information
display_instances() {
    log "Displaying instance information..."
    
    source_openstack
    
    echo ""
    echo "=========================================="
    echo "AI HPC Cluster Instances"
    echo "=========================================="
    echo ""
    
    # List all instances
    openstack server list
    
    echo ""
    echo "Instance Details:"
    echo "----------------"
    
    # Get detailed information for each instance
    instances=$(openstack server list --format value -c Name -c ID)
    
    while IFS= read -r line; do
        if [ -n "$line" ]; then
            name=$(echo $line | awk '{print $1}')
            id=$(echo $line | awk '{print $2}')
            
            echo ""
            echo "Instance: $name"
            echo "ID: $id"
            
            # Get instance details
            openstack server show $id --format table
        fi
    done <<< "$instances"
    
    echo ""
    echo "=========================================="
}

# Create user data script for instances
create_user_data() {
    log "Creating user data script..."
    
    cat > user-data.sh << 'EOF'
#!/bin/bash

# User data script for AI HPC instances
# This script runs when the instance boots

# Update system
apt-get update
apt-get upgrade -y

# Install essential packages
apt-get install -y \
    python3 \
    python3-pip \
    git \
    curl \
    wget \
    htop \
    vim \
    build-essential \
    cmake \
    gcc \
    g++ \
    make \
    unzip \
    software-properties-common

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sh get-docker.sh
usermod -aG docker ubuntu

# Install NVIDIA drivers (for GPU instances)
if lspci | grep -i nvidia; then
    echo "NVIDIA GPU detected, installing drivers..."
    apt-get install -y nvidia-driver-470
    apt-get install -y nvidia-cuda-toolkit
fi

# Install Python packages for AI/ML
pip3 install \
    numpy \
    pandas \
    matplotlib \
    seaborn \
    scikit-learn \
    tensorflow \
    torch \
    jupyter \
    notebook \
    ipykernel

# Create HPC user
useradd -m -s /bin/bash hpcuser
echo "hpcuser:hpc123" | chpasswd
usermod -aG sudo hpcuser
usermod -aG docker hpcuser

# Create HPC directories
mkdir -p /home/hpcuser/{workspace,data,results}
chown -R hpcuser:hpcuser /home/hpcuser

# Configure SSH for HPC user
mkdir -p /home/hpcuser/.ssh
chmod 700 /home/hpcuser/.ssh
chown hpcuser:hpcuser /home/hpcuser/.ssh

# Create welcome message
cat > /etc/motd << 'MOTD'
==========================================
AI HPC Cluster Instance
==========================================
Instance is ready for AI/ML workloads
GPU support: $(if lspci | grep -i nvidia; then echo "Available"; else echo "Not available"; fi)
Docker: $(if command -v docker &> /dev/null; then echo "Installed"; else echo "Not installed"; fi)
Python: $(python3 --version)
==========================================
MOTD

# Mark instance as ready
echo "Instance ready at $(date)" > /tmp/instance-ready.txt
echo "HPC user: hpcuser" >> /tmp/instance-ready.txt
echo "Password: hpc123" >> /tmp/instance-ready.txt

# Start services
systemctl enable docker
systemctl start docker

echo "User data script completed successfully"
EOF
    
    log "User data script created."
}

# Create instance with user data
create_instance_with_user_data() {
    local instance_name=$1
    local flavor=$2
    local image=$3
    
    log "Creating instance $instance_name with user data..."
    
    source_openstack
    
    # Create instance with user data
    openstack server create \
        --flavor $flavor \
        --image $image \
        --network internal \
        --security-group hpc-sg \
        --key-name ai-hpc-keypair \
        --user-data user-data.sh \
        --name $instance_name \
        --wait \
        $instance_name
    
    log "Instance $instance_name created with user data."
}

# Main menu
show_menu() {
    echo ""
    echo "=========================================="
    echo "AI HPC Cluster Instance Management"
    echo "=========================================="
    echo ""
    echo "1. Create instances via CLI"
    echo "2. Create instances via Heat template"
    echo "3. Assign floating IPs"
    echo "4. Display instance information"
    echo "5. Create instance with user data"
    echo "6. Access Horizon UI"
    echo "7. Exit"
    echo ""
    echo "=========================================="
}

# Access Horizon UI
access_horizon() {
    log "Opening Horizon UI..."
    
    echo ""
    echo "=========================================="
    echo "Horizon Dashboard Access"
    echo "=========================================="
    echo ""
    echo "URL: http://$CONTROLLER_IP"
    echo "Username: $ADMIN_USER"
    echo "Password: $ADMIN_PASSWORD"
    echo ""
    echo "Project: $PROJECT_NAME"
    echo "User: ai-hpc-user"
    echo "Password: $ADMIN_PASSWORD"
    echo ""
    echo "Opening browser..."
    
    # Try to open browser
    if command -v xdg-open &> /dev/null; then
        xdg-open "http://$CONTROLLER_IP"
    elif command -v open &> /dev/null; then
        open "http://$CONTROLLER_IP"
    else
        echo "Please open http://$CONTROLLER_IP in your browser"
    fi
    
    echo "=========================================="
}

# Main execution
main() {
    log "AI HPC Cluster Instance Management"
    
    # Create user data script
    create_user_data
    
    while true; do
        show_menu
        read -p "Select an option (1-7): " choice
        
        case $choice in
            1)
                create_instances_cli
                ;;
            2)
                create_instances_heat
                ;;
            3)
                assign_floating_ips
                ;;
            4)
                display_instances
                ;;
            5)
                echo "Available flavors: hpc-small, hpc-medium, hpc-large, gpu-small, gpu-medium, gpu-large"
                read -p "Enter instance name: " instance_name
                read -p "Enter flavor: " flavor
                read -p "Enter image (ubuntu-22.04, centos-8): " image
                create_instance_with_user_data $instance_name $flavor $image
                ;;
            6)
                access_horizon
                ;;
            7)
                log "Exiting..."
                exit 0
                ;;
            *)
                error "Invalid option. Please select 1-7."
                ;;
        esac
        
        echo ""
        read -p "Press Enter to continue..."
    done
}

# Run main function
main "$@"





