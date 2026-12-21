variable "region" {
  type = string
  default = "ap-south-1"
}
variable "viewer_cidr" {
  description = "Your current public IPv4 address with /32 suffix"
  type = string
  validation {
    condition = can(cidrnetmask(var.viewer_cidr)) && endswith(var.viewer_cidr, "/32")
    error_message = "Use a single trusted public IPv4 address ending in /32."
  }
}
variable "instance_type" {
  type = string
  default = "t3.micro"
}
