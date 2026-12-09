
output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.myec2.id
}

output "public_ip" {
  description = "Elastic IP address"
  value       = aws_eip.lb.public_ip
}

output "availability_zone" {
  description = "EC2 availability zone"
  value       = aws_instance.myec2.availability_zone
}

output "nginx_url" {
  description = "Nginx web server URL"
  value       = "http://${aws_eip.lb.public_ip}"
}
