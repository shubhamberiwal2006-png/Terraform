output "frontend_url" { value = "http://${aws_lb.this.dns_name}" }
output "backend_url" { value = "http://${aws_lb.this.dns_name}" }
output "api_url" { value = "http://${aws_lb.this.dns_name}/api" }
output "cluster_name" { value = aws_ecs_cluster.this.name }
output "service_names" { value = [for s in aws_ecs_service.app : s.name] }
