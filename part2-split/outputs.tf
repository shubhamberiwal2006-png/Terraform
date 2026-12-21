output "frontend_url" { value = "http://${aws_instance.frontend.public_ip}:3000" }
output "backend_url" { value = "http://${aws_instance.backend.public_ip}:5000" }
output "backend_private_ip" { value = aws_instance.backend.private_ip }
output "instance_ids" { value = [aws_instance.backend.id, aws_instance.frontend.id] }
