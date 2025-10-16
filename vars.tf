variable "region" {}              # add constraint e.g type and description and validation if you want only limited regions
variable "main_vpc_cidr" {}       # add constraint e.g type and description 
variable "public_subnets" {}      # add constraint e.g type and description, generally you will need more than one subnets so needs list/map
variable "private_subnets" {}     # add constraint e.g type and description , generally you will need more than one subnets so needs list/map
variable "external_access_ip" {}  # add constraint e.g type and description 