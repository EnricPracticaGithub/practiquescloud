
#Obtenemos las zonas de disponibilidad disponibles en la región de AWS#

data "aws_availability_zones" "available" {
  state = "available"
}


/*
### Definimos el CIDR de la VPC ###

resource "aws_vpc" "vpc_pt_1_5" -> Indica que estamos creando una VPC con el identificador vpc_pt_1_5.

  cidr_block = var.vpc_cidr -> Indicamos el rango de direcciones IP y la máscara en formato CIDR mediante la variable vpc_cidr.
  enable_dns_hostnames = true -> Permitimos que las instancias EC2 puedan recibir nombres DNS públicos cuando corresponda.
  enable_dns_support = true -> Permitimos que las instancias de esta VPC puedan realizar resoluciones DNS.
*/

resource "aws_vpc" "vpc_pt_1_5" {
  cidr_block = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}


/*
### Creamos las subnets públicas ###

resource "aws_subnet" "public" -> Indica que estamos creando subredes públicas con el identificador public.

  count = var.subnet_count -> Indicamos cuántas subredes públicas queremos crear mediante la variable subnet_count.

  vpc_id = aws_vpc.vpc_pt_1_5.id -> Indicamos que las subredes se crearán dentro de nuestra VPC.

  cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index) -> Dividimos la red principal en subredes más pequeñas.

    var.vpc_cidr -> Rango CIDR de nuestra VPC.
    8 -> Número de bits adicionales que utilizaremos para crear las subredes.
    count.index -> Índice de la subred que estamos creando. Empieza en 0.

  availability_zone -> Indicamos la zona de disponibilidad de AWS donde se creará cada subred.

  map_public_ip_on_launch = true -> Permitimos asignar automáticamente una IP pública a las nuevas instancias EC2 lanzadas en esta subnet.

  *NOTA*
  Utilizamos count.index para diferenciar las subredes.
  La primera tendrá el índice 0 y la segunda el índice 1.
*/

resource "aws_subnet" "public" {
  count = var.subnet_count

  vpc_id = aws_vpc.vpc_pt_1_5.id

  cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index)

  availability_zone = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]

  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-public-${count.index + 1}"
    Type = "public"
  }
}


/*
### Creamos las subnets privadas ###

resource "aws_subnet" "private" -> Indica que estamos creando subredes privadas con el identificador private.

  count = var.subnet_count -> Indicamos cuántas subredes privadas queremos crear.

  vpc_id = aws_vpc.vpc_pt_1_5.id -> Indicamos que las subredes se crearán dentro de nuestra VPC.

  cidr_block = cidrsubnet(var.vpc_cidr, 8, var.subnet_count + count.index) -> Generamos un rango CIDR diferente al de las subredes públicas.

    var.subnet_count -> Utilizamos este valor para empezar a numerar las subredes privadas después de las públicas.
    count.index -> Identifica cada subred privada.

  availability_zone -> Indicamos la zona de disponibilidad donde se creará cada subred.

  *NOTA*
  Si tenemos dos subredes públicas, las privadas empezarán a utilizar los índices 2 y 3.
  De esta forma evitamos que las redes públicas y privadas utilicen el mismo rango IP.
*/

resource "aws_subnet" "private" {
  count = var.subnet_count

  vpc_id = aws_vpc.vpc_pt_1_5.id

  cidr_block = cidrsubnet(var.vpc_cidr, 8, var.subnet_count + count.index)

  availability_zone = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]

  tags = {
    Name = "${var.project_name}-private-${count.index + 1}"
    Type = "private"
  }
}


/*
### Creamos el Internet Gateway y lo asociamos a la VPC ###

resource "aws_internet_gateway" "igw" -> Indica que estamos creando un Internet Gateway con el identificador igw.

  vpc_id = aws_vpc.vpc_pt_1_5.id -> Asociamos el Internet Gateway a nuestra VPC.

  *NOTA*
  El Internet Gateway se asocia directamente a la VPC, no individualmente a cada subnet.
*/

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.vpc_pt_1_5.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}


/*
### Creamos la tabla de rutas pública ###

resource "aws_route_table" "rt_public" -> Indicamos que estamos creando una tabla de rutas pública.

  vpc_id = aws_vpc.vpc_pt_1_5.id -> Indicamos que esta tabla de rutas pertenece a nuestra VPC.

  route -> Definimos una ruta de salida hacia Internet.

  cidr_block = "0.0.0.0/0" -> Indicamos que la ruta permite dirigir tráfico hacia cualquier destino IPv4.

  gateway_id = aws_internet_gateway.igw.id -> Indicamos que el tráfico utilizará nuestro Internet Gateway.
*/

resource "aws_route_table" "rt_public" {
  vpc_id = aws_vpc.vpc_pt_1_5.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}


/*
### Asociamos la tabla de rutas pública a las subnets públicas ###

resource "aws_route_table_association" "asociacion_publica" -> Indicamos que estamos asociando una tabla de rutas a una subnet.

  count = var.subnet_count -> Creamos una asociación por cada subnet pública.

  subnet_id = aws_subnet.public[count.index].id -> Seleccionamos la subnet pública correspondiente mediante su índice.

  route_table_id = aws_route_table.rt_public.id -> Indicamos la tabla de rutas pública que queremos asociar.

  *NOTA*
  Utilizamos count para no tener que crear una asociación individual para cada subnet.
*/

resource "aws_route_table_association" "asociacion_publica" {
  count = var.subnet_count

  subnet_id = aws_subnet.public[count.index].id

  route_table_id = aws_route_table.rt_public.id
}




/*
### Creamos un grupo de seguridad ###

resource "aws_security_group" "sg_01" -> Indicamos que estamos creando un grupo de seguridad con el identificador sg_01.

  description -> Descripción del grupo de seguridad.

  vpc_id = aws_vpc.vpc_pt_1_5.id -> Indicamos que el grupo de seguridad pertenece a nuestra VPC.

  *NOTA*
  Utilizaremos este mismo grupo de seguridad para las instancias públicas y privadas.
*/


resource "aws_security_group" "sg_01" {
  description = "Grupo de seguridad para las instancias."
  vpc_id = aws_vpc.vpc_pt_1_5.id

  tags = {
    Name = "${var.project_name}-sg"
  }
}


/*
### Especificamos las reglas de inbound ###

### Permitimos tráfico HTTP ###

resource "aws_vpc_security_group_ingress_rule" "http_01" -> Creamos una regla de entrada para permitir conexiones HTTP.

  ip_protocol = "tcp" -> Indicamos que utilizamos el protocolo TCP.
  from_port = 80 -> Indicamos el puerto de inicio.
  to_port = 80 -> Indicamos el puerto de destino.
  cidr_ipv4 = "0.0.0.0/0" -> Permitimos conexiones desde cualquier dirección IPv4.
*/


resource "aws_vpc_security_group_ingress_rule" "http_01" {
  security_group_id = aws_security_group.sg_01.id
  description = "Permitir HTTP"
  ip_protocol = "tcp"
  from_port = 80
  to_port = 80
  cidr_ipv4 = "0.0.0.0/0"
  tags = {
    Name = "${var.project_name}-http"
  }
}


/*
### Permitimos tráfico SSH ###

resource "aws_vpc_security_group_ingress_rule" "ssh_01" -> Creamos una regla de entrada para permitir conexiones SSH.

  ip_protocol = "tcp" -> Indicamos que utilizamos el protocolo TCP.
  from_port = 22 -> Indicamos el puerto SSH.
  to_port = 22 -> Indicamos el puerto SSH.
  cidr_ipv4 = var.my_ip -> Permitimos conexiones únicamente desde el rango CIDR indicado en nuestra variable my_ip.

  *NOTA*
  Utilizamos la variable my_ip para poder modificar la dirección IP autorizada sin tener que modificar directamente esta regla.
*/


resource "aws_vpc_security_group_ingress_rule" "ssh_01" {
  security_group_id = aws_security_group.sg_01.id
  description = "Permitir SSH"
  ip_protocol = "tcp"
  from_port = 22
  to_port = 22
  cidr_ipv4 = var.my_ip
  tags = {
    Name = "${var.project_name}-ssh"
  }
}


/*
### Permitimos tráfico ICMP desde nuestra VPC ###

resource "aws_vpc_security_group_ingress_rule" "icmp_01" -> Creamos una regla de entrada para permitir tráfico ICMP.

  ip_protocol = "icmp" -> Indicamos que utilizamos el protocolo ICMP.

  from_port = -1 -> Indicamos todos los tipos de mensajes ICMP disponibles.

  to_port = -1 -> Indicamos todos los códigos ICMP disponibles.

  cidr_ipv4 = var.vpc_cidr -> Permitimos tráfico ICMP únicamente desde el rango CIDR de nuestra VPC.

  *NOTA*
  De esta forma evitamos permitir tráfico ICMP procedente de direcciones IP externas a nuestra VPC.
*/


resource "aws_vpc_security_group_ingress_rule" "icmp_01" {
  security_group_id = aws_security_group.sg_01.id
  description = "Permitir ICMP desde la VPC"
  ip_protocol = "icmp"
  from_port = -1
  to_port = -1
  cidr_ipv4 = var.vpc_cidr
  tags = {
    Name = "${var.project_name}-icmp"
  }
}


/*
### Especificamos las reglas de outbound ###

resource "aws_vpc_security_group_egress_rule" "salida_01" -> Creamos una regla de salida para permitir el tráfico desde las instancias.

  ip_protocol = "-1" -> Indicamos que permitimos todos los protocolos disponibles.

  cidr_ipv4 = "0.0.0.0/0" -> Permitimos tráfico de salida hacia cualquier dirección IPv4.
*/


resource "aws_vpc_security_group_egress_rule" "salida_01" {
  security_group_id = aws_security_group.sg_01.id
  ip_protocol = "-1"
  cidr_ipv4 = "0.0.0.0/0"
  tags = {
    Name = "${var.project_name}-AllEgress"
  }
}


/*
### Creamos las instancias EC2 públicas ###

resource "aws_instance" "public" -> Indicamos que estamos creando instancias EC2 públicas.

  count = var.instance_count * var.subnet_count -> Indicamos cuántas instancias queremos crear.
  Multiplicamos el número de instancias por subnet por el número de subnets públicas.

  ami = var.instance_ami -> Indicamos la imagen de AWS que utilizaremos.

  instance_type = var.instance_type -> Indicamos el tipo de instancia EC2.

  subnet_id -> Seleccionamos la subnet pública donde se desplegará cada instancia.

  count.index % var.subnet_count -> Distribuimos las instancias entre las subnets públicas disponibles.

  key_name = "vockey" -> Indicamos el par de claves que utilizaremos para las conexiones SSH.

  vpc_security_group_ids -> Asociamos el grupo de seguridad creado anteriormente.

  *NOTA*
  Utilizamos count para automatizar la creación de instancias y distribuirlas entre las subnets públicas.
*/


resource "aws_instance" "public" {
  count = var.instance_count * var.subnet_count

  ami = var.instance_ami
  instance_type = var.instance_type

  subnet_id = aws_subnet.public[count.index % var.subnet_count].id

  key_name = "vockey"

  vpc_security_group_ids = [aws_security_group.sg_01.id]

  tags = {
    Name = "${var.project_name}-public-ec2-${count.index + 1}"
    Type = "public"
  }
}


/*
### Creamos las instancias EC2 privadas ###

resource "aws_instance" "private" -> Indicamos que estamos creando instancias EC2 privadas.

  count = var.instance_count * var.subnet_count -> Indicamos cuántas instancias privadas queremos crear.

  ami = var.instance_ami -> Indicamos la imagen de AWS que utilizaremos.

  instance_type = var.instance_type -> Indicamos el tipo de instancia EC2.

  subnet_id -> Seleccionamos la subnet privada donde se desplegará cada instancia.

  count.index % var.subnet_count -> Distribuimos las instancias entre las subnets privadas disponibles.

  key_name = "vockey" -> Indicamos el par de claves que utilizaremos para las conexiones SSH.

  vpc_security_group_ids -> Asociamos el grupo de seguridad creado anteriormente.

  *NOTA*
  Las instancias privadas no recibirán automáticamente una IP pública.
  Por tanto, no tendrán acceso directo desde Internet.
*/


resource "aws_instance" "private" {
  count = var.instance_count * var.subnet_count

  ami = var.instance_ami
  instance_type = var.instance_type

  subnet_id = aws_subnet.private[count.index % var.subnet_count].id

  key_name = "vockey"

  vpc_security_group_ids = [aws_security_group.sg_01.id]

  tags = {
    Name = "${var.project_name}-private-ec2-${count.index + 1}"
    Type = "private"
  }
}


/*
### Obtenemos la información de la cuenta de AWS ###

data "aws_caller_identity" "current" -> Obtenemos información de la cuenta de AWS que estamos utilizando.

  Utilizaremos el identificador de la cuenta para generar un nombre de bucket S3 que sea único.
*/

data "aws_caller_identity" "current" {}


/*
### Creamos un bucket S3 de forma condicional ###

resource "aws_s3_bucket" "bucket" -> Indicamos que estamos creando un recurso de tipo bucket S3.

  count = var.create_s3_bucket ? 1 : 0 -> Utilizamos una condición para controlar la creación del bucket.

    Si create_s3_bucket es true -> Creamos un bucket.
    Si create_s3_bucket es false -> No creamos ningún bucket.

  bucket -> Indicamos el nombre del bucket S3.

  *NOTA*
  Los nombres de los buckets S3 deben ser únicos globalmente.
  Por eso utilizamos el identificador de nuestra cuenta de AWS junto al nombre del proyecto.
*/

resource "aws_s3_bucket" "bucket" {
  count = var.create_s3_bucket ? 1 : 0

  bucket = lower("${var.project_name}-${data.aws_caller_identity.current.account_id}")

  tags = {
    Name = "${var.project_name}-bucket"
  }
}
