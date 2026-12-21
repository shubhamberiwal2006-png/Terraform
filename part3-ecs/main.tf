module "network" {
  source = "../modules/network"
  name = "tf-ecs"
  cidr = "10.62.0.0/16"
  subnet_count = 2
}
resource "aws_security_group" "alb" {
  name_prefix = "tf-workshop-alb-"
  vpc_id = module.network.vpc_id
}
resource "aws_vpc_security_group_egress_rule" "alb_all" {
  security_group_id = aws_security_group.alb.id
  ip_protocol = "-1"
  cidr_ipv4 = "0.0.0.0/0"
}
resource "aws_vpc_security_group_ingress_rule" "alb_80" {
  security_group_id = aws_security_group.alb.id
  cidr_ipv4 = var.viewer_cidr
  ip_protocol = "tcp"
  from_port = 80
  to_port = 80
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
resource "aws_security_group" "frontend" {
  name_prefix = "tf-workshop-frontend-"
  vpc_id = module.network.vpc_id
}
resource "aws_vpc_security_group_egress_rule" "frontend_all" {
  security_group_id = aws_security_group.frontend.id
  ip_protocol = "-1"
  cidr_ipv4 = "0.0.0.0/0"
}
resource "aws_vpc_security_group_ingress_rule" "backend_from_alb" {
  security_group_id = aws_security_group.backend.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol = "tcp"
  from_port = 5000
  to_port = 5000
}
resource "aws_vpc_security_group_ingress_rule" "frontend_from_alb" {
  security_group_id = aws_security_group.frontend.id
  referenced_security_group_id = aws_security_group.alb.id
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

data "aws_ecr_repository" "app" {
  for_each = toset(["backend", "frontend"])
  name = "tf-workshop-${each.key}"
}
resource "aws_ecs_cluster" "this" { name = "tf-workshop-cluster" }
resource "aws_service_discovery_private_dns_namespace" "this" {
  name = "terraform-workshop.internal"
  vpc = module.network.vpc_id
}
resource "aws_service_discovery_service" "backend" {
  name = "backend"
  dns_config {
    namespace_id = aws_service_discovery_private_dns_namespace.this.id
    dns_records {
      ttl = 10
      type = "A"
    }
    routing_policy = "MULTIVALUE"
  }
}
resource "aws_iam_role" "execution" {
  name_prefix = "tf-workshop-ecs-"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ecs-tasks.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}
resource "aws_iam_role_policy_attachment" "execution" {
  role = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}
locals {
  ports = { backend = 5000, frontend = 3000 }
  security_groups = { backend = aws_security_group.backend.id, frontend = aws_security_group.frontend.id }
}
resource "aws_cloudwatch_log_group" "app" {
  for_each = local.ports
  name = "/ecs/tf-workshop-${each.key}"
  retention_in_days = 1
}
resource "aws_ecs_task_definition" "app" {
  for_each = local.ports
  family = "tf-workshop-${each.key}"
  requires_compatibilities = ["FARGATE"]
  network_mode = "awsvpc"
  cpu = "256"
  memory = "512"
  execution_role_arn = aws_iam_role.execution.arn
  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture = "X86_64"
  }
  container_definitions = jsonencode([{
    name = each.key
    image = "${data.aws_ecr_repository.app[each.key].repository_url}:${var.image_tag}"
    essential = true
    portMappings = [{ containerPort = each.value, protocol = "tcp" }]
    environment = each.key == "frontend" ? [{ name = "BACKEND_URL", value = "http://backend.terraform-workshop.internal:5000" }] : []
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group = aws_cloudwatch_log_group.app[each.key].name
        awslogs-region = var.region
        awslogs-stream-prefix = "ecs"
      }
    }
  }])
}
resource "aws_lb" "this" {
  name = "tf-workshop-alb"
  load_balancer_type = "application"
  internal = false
  subnets = module.network.subnet_ids
  security_groups = [aws_security_group.alb.id]
}
resource "aws_lb_target_group" "app" {
  for_each = local.ports
  name = "tf-workshop-${each.key}"
  port = each.value
  protocol = "HTTP"
  target_type = "ip"
  vpc_id = module.network.vpc_id
  deregistration_delay = 10
  health_check {
    path = "/health"
    matcher = "200"
    interval = 15
    healthy_threshold = 2
    unhealthy_threshold = 2
  }
}
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port = 80
  protocol = "HTTP"
  default_action {
    type = "forward"
    target_group_arn = aws_lb_target_group.app["frontend"].arn
  }
}
resource "aws_lb_listener_rule" "api" {
  listener_arn = aws_lb_listener.http.arn
  priority = 10
  action {
    type = "forward"
    target_group_arn = aws_lb_target_group.app["backend"].arn
  }
  condition {
    path_pattern { values = ["/api", "/submit"] }
  }
}
resource "aws_ecs_service" "app" {
  for_each = local.ports
  name = "tf-workshop-${each.key}"
  cluster = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.app[each.key].arn
  desired_count = 1
  launch_type = "FARGATE"
  wait_for_steady_state = true
  health_check_grace_period_seconds = 60
  deployment_circuit_breaker {
    enable = true
    rollback = true
  }
  network_configuration {
    subnets = module.network.subnet_ids
    security_groups = [local.security_groups[each.key]]
    assign_public_ip = true
  }
  load_balancer {
    target_group_arn = aws_lb_target_group.app[each.key].arn
    container_name = each.key
    container_port = each.value
  }
  dynamic "service_registries" {
    for_each = each.key == "backend" ? [1] : []
    content { registry_arn = aws_service_discovery_service.backend.arn }
  }
  depends_on = [aws_lb_listener.http, aws_lb_listener_rule.api, aws_iam_role_policy_attachment.execution, aws_vpc_security_group_egress_rule.backend_all, aws_vpc_security_group_egress_rule.frontend_all]
}
