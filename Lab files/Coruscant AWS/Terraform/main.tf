# --- 1. THE CONNECTION ---
provider "aws" {
  region = "ap-south-2" 
}

# --- 2. THE BLUEPRINT DATA ---
variable "vpc_configs" {
  default = {
    "The-Bridge"           = "10.0.0.0/16"
    "The-Training-Grounds" = "10.1.0.0/16"
    "The-Outer-Rim"        = "10.2.0.0/16"
    "The-Arsenal"          = "10.3.0.0/16"
    "The-Vault"            = "10.254.0.0/16"
    "The-Sanitizer"        = "10.255.0.0/16"
  }
}

# --- 3. THE VPC MANIFEST ---
resource "aws_vpc" "imperial_vpcs" {
  for_each             = var.vpc_configs
  cidr_block           = each.value
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = { Name = each.key }
}

# --- 4. THE SUBNET MANIFEST ---
resource "aws_subnet" "imperial_subnets" {
  for_each   = aws_vpc.imperial_vpcs
  vpc_id     = each.value.id
  cidr_block = cidrsubnet(each.value.cidr_block, 8, 1)
  tags       = { Name = "${each.key}-Private" }
}

# --- 5. THE SHIELD GENERATORS (Security Groups) ---
resource "aws_security_group" "imperial_sg" {
  for_each = aws_vpc.imperial_vpcs
  name     = "${each.key}-sg"
  vpc_id   = each.value.id
  tags     = { Name = "${each.key}-sg" }
  # We leave this empty of 'ingress' blocks to avoid conflicts
}

# Allow Ping (ICMP) for all VPCs
resource "aws_vpc_security_group_ingress_rule" "allow_ping" {
  for_each          = aws_security_group.imperial_sg
  security_group_id = each.value.id
  ip_protocol       = "icmp"
  from_port         = -1
  to_port           = -1
  cidr_ipv4         = "10.0.0.0/8"
}

# Allow SSH via EICE for THE BRIDGE only
resource "aws_vpc_security_group_ingress_rule" "allow_bridge_ssh" {
  security_group_id = aws_security_group.imperial_sg["The-Bridge"].id
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = "0.0.0.0/0"
}

# Allow Global Outbound
resource "aws_vpc_security_group_egress_rule" "allow_all_outbound" {
  for_each          = aws_security_group.imperial_sg
  security_group_id = each.value.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# --- 6. THE IMPERIAL CLEARANCE (IAM) ---
resource "aws_iam_role" "ssm_role" {
  name = "Imperial-SSM-Role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm_attach" {
  role       = aws_iam_role.ssm_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm_profile" {
  name = "Imperial-Instance-Profile"
  role = aws_iam_role.ssm_role.name
}

# --- 7. THE STEALTH DOCKING PORT (EICE) ---
resource "aws_ec2_instance_connect_endpoint" "bridge_eice" {
  subnet_id          = aws_subnet.imperial_subnets["The-Bridge"].id
  security_group_ids = [aws_security_group.imperial_sg["The-Bridge"].id]
  tags               = { Name = "Bridge-EICE" }
}

# --- 8. THE CREW (EC2) ---
data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }
}

resource "aws_instance" "bridge_scout" {
  ami                  = data.aws_ami.amazon_linux_2023.id
  instance_type        = "t3.micro"
  subnet_id            = aws_subnet.imperial_subnets["The-Bridge"].id
  iam_instance_profile = aws_iam_instance_profile.ssm_profile.name
  vpc_security_group_ids = [aws_security_group.imperial_sg["The-Bridge"].id]
  tags = { Name = "Bridge-Scout" }
}

resource "aws_instance" "training_scout" {
  ami           = data.aws_ami.amazon_linux_2023.id
  instance_type = "t3.micro"
  subnet_id     = aws_subnet.imperial_subnets["The-Training-Grounds"].id
  vpc_security_group_ids = [aws_security_group.imperial_sg["The-Training-Grounds"].id]
  tags = { Name = "Training-Scout" }
}
# 1. THE HYPERSPACE LANE (VPC Peering)
resource "aws_vpc_peering_connection" "bridge_to_training" {
  vpc_id        = aws_vpc.imperial_vpcs["The-Bridge"].id
  peer_vpc_id   = aws_vpc.imperial_vpcs["The-Training-Grounds"].id
  auto_accept   = true

  tags = { Name = "Bridge-to-Training-Peering" }
}

# 2. NAVIGATIONAL CHARTS (Routes)
# Route in The-Bridge to reach The-Training-Grounds
resource "aws_route" "bridge_to_training_route" {
  route_table_id            = aws_vpc.imperial_vpcs["The-Bridge"].main_route_table_id
  destination_cidr_block    = "10.1.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.bridge_to_training.id
}

# Route in The-Training-Grounds to reach The-Bridge
resource "aws_route" "training_to_bridge_route" {
  route_table_id            = aws_vpc.imperial_vpcs["The-Training-Grounds"].main_route_table_id
  destination_cidr_block    = "10.0.0.0/16"
  vpc_peering_connection_id = aws_vpc_peering_connection.bridge_to_training.id
}
data "aws_region" "current" {}

output "validation_region" {
  description = "The region Terraform is currently targeting"
  value       = data.aws_region.current.name
}