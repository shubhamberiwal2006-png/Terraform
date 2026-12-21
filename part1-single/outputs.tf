output "frontend_url" { value = "http://${aws_instance.single.public_ip}:3000" }
output "backend_url" { value = "http://${aws_instance.single.public_ip}:5000" }
output "instance_id" { value = aws_instance.single.id }
