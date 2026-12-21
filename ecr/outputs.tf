output "backend_repository" { value = aws_ecr_repository.app["backend"].repository_url }
output "frontend_repository" { value = aws_ecr_repository.app["frontend"].repository_url }
