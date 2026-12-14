resource "aws_vpc" "taller" {
  cidr_block = "10.20.0.0/16"

  tags = {
    Name = "taller"
  }
}

resource "aws_subnet" "publica" {
  vpc_id            = aws_vpc.taller.id
  cidr_block        = "10.20.1.0/24"
  availability_zone = data.aws_availability_zones.disponibles.names[0]

  tags = {
    Name = "taller-publica"
  }
}

resource "aws_internet_gateway" "taller" {
  vpc_id = aws_vpc.taller.id

  tags = {
    Name = "taller"
  }
}

resource "aws_route_table" "publica" {
  vpc_id = aws_vpc.taller.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.taller.id
  }

  tags = {
    Name = "taller-publica"
  }
}

resource "aws_route_table_association" "publica" {
  subnet_id      = aws_subnet.publica.id
  route_table_id = aws_route_table.publica.id
}
