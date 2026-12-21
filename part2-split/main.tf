module "network" {
  source = "../modules/network"
  name = "tf-split"
  cidr = "10.61.0.0/16"
  subnet_count = 2
}
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}
resource "aws_security_group" "backend" {
  name_prefix = "tf-workshop-backend-"
  vpc_id = module.network.vpc_id
}
resource "aws_vpc_security_group_egress_rule" "backend_all" {
  security_group_id = aws_security_group.backend.id
  ip_protocol = "-1"
  cidr_ipv4 = "0.0.0.0/0"
}
resource "aws_vpc_security_group_ingress_rule" "backend_5000" {
  security_group_id = aws_security_group.backend.id
  cidr_ipv4 = var.viewer_cidr
  ip_protocol = "tcp"
  from_port = 5000
  to_port = 5000
}
resource "aws_security_group" "frontend" {
  name_prefix = "tf-workshop-frontend-"
  vpc_id = module.network.vpc_id
}
resource "aws_vpc_security_group_egress_rule" "frontend_all" {
  security_group_id = aws_security_group.frontend.id
  ip_protocol = "-1"
  cidr_ipv4 = "0.0.0.0/0"
}
resource "aws_vpc_security_group_ingress_rule" "frontend_3000" {
  security_group_id = aws_security_group.frontend.id
  cidr_ipv4 = var.viewer_cidr
  ip_protocol = "tcp"
  from_port = 3000
  to_port = 3000
}
resource "aws_vpc_security_group_ingress_rule" "backend_from_frontend" {
  security_group_id = aws_security_group.backend.id
  referenced_security_group_id = aws_security_group.frontend.id
  ip_protocol = "tcp"
  from_port = 5000
  to_port = 5000
}
resource "aws_instance" "backend" {
  ami = data.aws_ssm_parameter.ubuntu.value
  instance_type = var.instance_type
  subnet_id = module.network.subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.backend.id]
  associate_public_ip_address = true
  user_data_replace_on_change = true
  user_data_base64 = base64gzip(templatefile("${path.module}/../scripts/ec2-init.sh.tftpl", {
    backend = true
    frontend = false
    backend_url = "http://127.0.0.1:5000"
    backend_app = base64gzip(file("${path.module}/../app/backend/app.py"))
    backend_requirements = base64gzip(file("${path.module}/../app/backend/requirements.txt"))
    frontend_server = base64gzip(file("${path.module}/../app/frontend/server.js"))
    frontend_package = base64gzip(file("${path.module}/../app/frontend/package.json"))
    frontend_lock = base64gzip(file("${path.module}/../app/frontend/package-lock.json"))
    frontend_css = base64gzip(file("${path.module}/../app/frontend/public/style.css"))
  }))
  metadata_options { http_tokens = "required" }
  credit_specification { cpu_credits = "standard" }
  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted = true
    delete_on_termination = true
  }
  tags = { Name = "tf-workshop-backend" }
  depends_on = [module.network, aws_vpc_security_group_egress_rule.backend_all, aws_vpc_security_group_egress_rule.frontend_all]
}
resource "aws_instance" "frontend" {
  ami = data.aws_ssm_parameter.ubuntu.value
  instance_type = var.instance_type
  subnet_id = module.network.subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.frontend.id]
  associate_public_ip_address = true
  user_data_replace_on_change = true
  user_data_base64 = base64gzip(templatefile("${path.module}/../scripts/ec2-init.sh.tftpl", {
    backend = false
    frontend = true
    backend_url = "http://${aws_instance.backend.private_ip}:5000"
    backend_app = base64gzip(file("${path.module}/../app/backend/app.py"))
    backend_requirements = base64gzip(file("${path.module}/../app/backend/requirements.txt"))
    frontend_server = base64gzip(file("${path.module}/../app/frontend/server.js"))
    frontend_package = base64gzip(file("${path.module}/../app/frontend/package.json"))
    frontend_lock = base64gzip(file("${path.module}/../app/frontend/package-lock.json"))
    frontend_css = base64gzip(file("${path.module}/../app/frontend/public/style.css"))
  }))
  metadata_options { http_tokens = "required" }
  credit_specification { cpu_credits = "standard" }
  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted = true
    delete_on_termination = true
  }
  tags = { Name = "tf-workshop-frontend" }
  depends_on = [module.network, aws_vpc_security_group_egress_rule.backend_all, aws_vpc_security_group_egress_rule.frontend_all]
}
