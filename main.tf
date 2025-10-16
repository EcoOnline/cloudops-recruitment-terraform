resource "aws_vpc" "Main" {            # add some explanation here about the vpc description and tags 
  cidr_block       = var.main_vpc_cidr # vpc is nameless and needs to be named with tag, unless you fancy hunting around your vpc each time
  instance_tenancy = "default"
}

resource "aws_internet_gateway" "IGW" { # add comments here to say why/what this is for and add tags 
  vpc_id = aws_vpc.Main.id
}

resource "aws_subnet" "publicsubnets" { # add comments here to say what/why this is here for
  vpc_id     = aws_vpc.Main.id
  cidr_block = var.public_subnets # this subnet does not have availabilty zone and needs one, also name it with other tags as needed
}

resource "aws_subnet" "privatesubnets" { # add comments here to say why/what this is for. again the subnet block does not have availabilty zone andand needs one and no tags defined here.
  vpc_id     = aws_vpc.Main.id
  cidr_block = var.private_subnets
}

resource "aws_route_table" "PublicRT" { # add comments here to explain this
  vpc_id = aws_vpc.Main.id
  route {
    cidr_block = "0.0.0.0/0" # use variable here, locals will suffice. Also name it with tag and other tags as needed e.g environment, department, team,  etc
    gateway_id = aws_internet_gateway.IGW.id
  }
}

resource "aws_route_table" "PrivateRT" { # add comments here to explain this     
  vpc_id = aws_vpc.Main.id
  route {
    cidr_block     = "0.0.0.0/0" # use variable here, locals will suffice. add tags.
    nat_gateway_id = aws_nat_gateway.NATgw.id
  }
}

resource "aws_route_table_association" "PublicRTassociation" { # add comments here to explain this 
  subnet_id      = aws_subnet.publicsubnets.id
  route_table_id = aws_route_table.PublicRT.id
}

resource "aws_route_table_association" "PrivateRTassociation" { # add comments here to explain this 
  subnet_id      = aws_subnet.privatesubnets.id
  route_table_id = aws_route_table.PrivateRT.id
}
resource "aws_eip" "nateIP" { # no tags here as well for eip, needs some tagging
}

resource "aws_nat_gateway" "NATgw" { # tags missing
  allocation_id = aws_eip.nateIP.id
  subnet_id     = aws_subnet.publicsubnets.id
}

resource "aws_instance" "app_server" {
  ami             = "ami-830c94e3"                   # make this a variable
  instance_type   = "t2.micro"                       # make this a variable
  security_groups = ["app_server_sg", "http_access"] # this won't work, you need security group here in the form of aws_security_grou.app_server_sg.id, not  strings 
  subnet_id       = aws_subnet.publicsubnets.id

  tags = {
    Name = "AppServer"
  }
}

resource "aws_lb_target_group" "app_server_tg" {
  name       = "app_server_tg"
  port       = 8080   # make this a variable
  protocol   = "HTTP" # another candiate to be made variable
  vpc_id     = aws_vpc.Main.id
  slow_start = 0

  load_balancing_algorithm_type = "round_robin"

  stickiness {
    enabled = false
    type    = "lb_cookie"
  }

  health_check {
    enabled             = true
    port                = 8081
    interval            = 30
    protocol            = "HTTP"
    path                = "/health"
    matcher             = "200"
    healthy_threshold   = 3
    unhealthy_threshold = 3
  }
}

resource "aws_lb_target_group_attachment" "app_server_tg_attachment" { # why not use here auto scaling group and set max 1 if that is what are after. Ofcourse if it is production max/min needs to be higher than 1.
  for_each = aws_instance.app_server                                   # I don't see the need of for_each loop while it is just one instance in the play.

  target_group_arn = aws_lb_target_group.app_server_tg.arn
  target_id        = each.value.id # aws_instance.app_server.id can be replaced with each.value.id 
  port             = 8080          # make this a variable
}

resource "aws_lb" "app_lb" {
  name               = "app-lb"
  load_balancer_type = "application"
  subnets            = [aws_subnet.publicsubnets.id] # you need min 2 availabilty zones, one won't cut it.
  security_groups    = [aws_security_group.alb_sg.id]

  tags = {
    Name = "AppLoadBalancer"
  }
}

resource "aws_lb_listener" "app_lb_listener" {
  load_balancer_arn = aws_lb.app_lb.arn
  port              = 80     # make this a variable
  protocol          = "HTTP" # make this a variable

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app_server_tg.arn
  }
}

resource "aws_security_group" "alb_sg" {
  name        = "alb-security-group"
  description = "Security group for the Application Load Balancer"

  ingress { # better make this security rule rather than inline similar  to http_access
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress { # better make this security rule rather than inline similar to http_access
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}



resource "aws_security_group" "app_server_sg" {
  name = "app-server-sg"


  #Incoming traffic
  ingress {          # better make this security rule rather than inline similar http_access
    from_port   = 22 # lots of hardcoding e.g from_port, to_port, protocol, cidr block, etc. All need to be vaiibles
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["54.11.12.13/32"]
  }

  #Outgoing traffic
  egress { # better make this security rule rather than inline similar http_access
    protocol    = "-1"
    to_port     = 0
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group_rule" "http_access" { # this decouples security rule and securityg group resource. Apply same for port 22 and the other egress above
  security_group_id = aws_security_group.app_server_sg.id
  type              = "ingress"
  from_port         = 80 # again some hardcording going on here, variable will be better
  to_port           = 80 # make this a  variable
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"] # make this a  variable
}

#whhere are the db subnets and subnet groups ?
resource "aws_db_instance" "rds_instance" {
  allocated_storage   = 20              # variable will do here
  identifier          = "rds-terraform" # name also can be variable
  storage_type        = "gp2"
  engine              = "mysql"
  engine_version      = "8.0.27"      # same applies to version and db size
  instance_class      = "db.t2.micro" # variable is better than hardcoding  
  username            = "appserver"   # this will lead  to securit breach , make it variable with senstive on and it needs to be in secrets encrypted e.g in aws secrets, your CI/CD secrets, etc  
  password            = "abc123!@£"   # this will lead  to securit breach , set senstive on and it needs to be in secrets encrypted
  publicly_accessible = true          # generally db should be in private subnets, unless there is valid business reason!
  skip_final_snapshot = true

  tags = {
    Name = "db-server"
  }
}
