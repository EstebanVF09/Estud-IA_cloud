data "aws_availability_zones" "disponibles" {
  state = "available"
}

resource "aws_subnet" "rds_a" {
  vpc_id            = aws_vpc.taller.id
  cidr_block        = "10.20.10.0/24"
  availability_zone = data.aws_availability_zones.disponibles.names[0]

  tags = {
    Name = "taller-rds-a"
  }
}

resource "aws_subnet" "rds_b" {
  vpc_id            = aws_vpc.taller.id
  cidr_block        = "10.20.11.0/24"
  availability_zone = data.aws_availability_zones.disponibles.names[1]

  tags = {
    Name = "taller-rds-b"
  }
}

resource "aws_db_subnet_group" "taller" {
  name       = "taller"
  subnet_ids = [aws_subnet.rds_a.id, aws_subnet.rds_b.id]

  tags = {
    Name = "taller"
  }
}

resource "aws_security_group" "ec2" {
  name   = "taller-ec2"
  vpc_id = aws_vpc.taller.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "taller-ec2"
  }
}

resource "aws_security_group" "rds" {
  name   = "taller-rds"
  vpc_id = aws_vpc.taller.id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.ec2.id]
  }

  tags = {
    Name = "taller-rds"
  }
}

resource "aws_db_instance" "taller" {
  identifier             = "taller"
  engine                 = "postgres"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  db_name                = "taller"
  username               = "taller"
  password               = var.db_password
  db_subnet_group_name   = aws_db_subnet_group.taller.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  skip_final_snapshot    = true

  tags = {
    Name = "taller"
  }
}
