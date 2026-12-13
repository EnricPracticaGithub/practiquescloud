
# Despliegue automatizado de infraestructura con Terraform (IaC)

## **Objetivo de la PoC:**

1. Crear una VPC principal utilizando variables.
2. Crear dos subnets públicas distribuidas en diferentes zonas de disponibilidad.
3. Crear dos subnets privadas distribuidas en las zonas de disponibilidad disponibles.
4. Crear un Internet Gateway (IGW) asociado a la VPC.
5. Configurar una tabla de rutas pública para permitir la conectividad a Internet de las subnets públicas.
6. Crear un Security Group con reglas específicas de entrada y salida.
7. Crear instancias EC2 públicas y privadas utilizando `count`.
8. Crear un bucket S3 de forma condicional mediante la variable `create_s3_bucket`.
9. Crear outputs para mostrar la información de las instancias y del bucket S3.

## Requisitos previos:

- Tener una cuenta de AWS activa.
- Tener Terraform instalado.
- Disponer de credenciales de AWS configuradas.
- Tener disponible el Key Pair `vockey`.
- Utilizar la región `us-east-1`.
- Disponer de una IP pública para configurar las conexiones SSH.

## Diseño de referencia de la topología:

![Topologia](assets/pt-1-5_topologia.png)

---

# 1. Configuración de variables

Creamos el fichero `variables.tf`, donde definimos las variables que utilizaremos para configurar nuestra infraestructura.

De esta forma evitamos tener que escribir directamente los valores de configuración en los recursos y podemos modificarlos desde un único lugar.

Las variables utilizadas son:

- `region`: Región de AWS donde desplegaremos los recursos.
- `project_name`: Nombre que utilizaremos para identificar nuestro proyecto.
- `instance_count`: Número de instancias por subnet.
- `subnet_count`: Número de subnets públicas y privadas que queremos crear.
- `instance_type`: Tipo de instancia EC2.
- `instance_ami`: Imagen de AWS que utilizaremos para las instancias.
- `create_s3_bucket`: Variable booleana que controla la creación del bucket S3.
- `vpc_cidr`: Rango de direcciones IP de nuestra VPC.
- `my_ip`: Rango CIDR desde el que permitiremos las conexiones SSH.

## 1.1. Asignación de valores a las variables

Creamos el fichero `dev.tfvars`, donde asignamos los valores que utilizaremos durante el despliegue.

```hcl
region = "us-east-1"
project_name = "pt1-5-enric"
vpc_cidr = "10.0.0.0/16"

instance_count = 1
subnet_count = 2

instance_type = "t3.micro"
instance_ami = "ami-04b938437b69a2c9c"

create_s3_bucket = true

my_ip = "TU_IP_PUBLICA/32"
```

**NOTA:**

La variable `my_ip` debe contener la dirección IP pública de nuestra preferencia (por ejemplo la de nuestra casa) seguida de `/32`, para permitir únicamente conexiones SSH desde esa dirección.

---

# 2. Configuración del proveedor de AWS

Creamos el fichero `provider.tf`, donde definimos el proveedor de AWS y utilizamos la variable `region` para indicar la región donde se desplegarán los recursos.

```hcl
provider "aws" {
  region = var.region
}
```

---

# 3. Creación de la infraestructura de red

Toda la infraestructura de red se define en el fichero `main.tf`.

## 3.1. Creando la VPC principal

Definimos una VPC utilizando la variable `vpc_cidr`, que contiene el rango de direcciones IP de nuestra red principal.

También habilitamos las opciones de resolución DNS y nombres DNS para las instancias que utilicen esta VPC.

## 3.2. Creando las subnets públicas

Creamos las subnets públicas utilizando el recurso `aws_subnet` y la variable `subnet_count`.

Para evitar tener que declarar cada subnet individualmente, utilizamos `count`, que permite generar tantos recursos como indique la variable.

Utilizamos la función `cidrsubnet()` para dividir el rango CIDR de nuestra VPC en redes más pequeñas y asignar un rango diferente a cada subnet.

También utilizamos las zonas de disponibilidad disponibles en AWS para distribuir las subnets.

Activamos `map_public_ip_on_launch` para permitir la asignación automática de direcciones IPv4 públicas a las instancias EC2 que se lancen en estas subnets.

## 3.3. Creando las subnets privadas

Repetimos el procedimiento anterior para crear las subnets privadas.

La diferencia principal está en el direccionamiento CIDR y que estas subnets no usaran map_public_ip_on_launch: utilizamos `var.subnet_count + count.index` para continuar la numeración de las subnets públicas, para evitar que ambas utilicen los mismos rangos IP y debemos retirar la linea de map_public_ip_on_launch para evitar que se le asigne una IP publica a las instancias EC2 que se lancen en estas subnets.

De esta manera mantenemos separadas las redes públicas y privadas.

## 3.4. Creando el Internet Gateway

Creamos un recurso `aws_internet_gateway` y lo asociamos directamente a nuestra VPC.

Este recurso permitirá establecer conectividad entre nuestra VPC e Internet cuando las subnets dispongan de las rutas correspondientes.

## 3.5. Creando la tabla de rutas pública

Creamos una tabla de rutas mediante el recurso `aws_route_table`.

Dentro de ella definimos una ruta por defecto utilizando el destino `0.0.0.0/0`, que representa cualquier destino IPv4.

Indicamos el identificador de nuestro Internet Gateway como destino de salida para ese tráfico.

## 3.6. Asociando las subnets públicas a la tabla de rutas

Utilizamos el recurso `aws_route_table_association` para asociar las subnets públicas a nuestra tabla de rutas.

Utilizamos nuevamente `count` para generar automáticamente una asociación por cada subnet pública creada.

---

# 4. Creación del Security Group

Creamos un grupo de seguridad mediante el recurso `aws_security_group`, que utilizaremos para controlar el tráfico de entrada y salida de las instancias EC2.

El grupo de seguridad estará asociado a nuestra VPC.

## 4.1. Reglas de entrada (Inbound)

Configuramos tres reglas de entrada:

### HTTP (puerto 80)

Permitimos conexiones HTTP desde cualquier dirección IPv4.

Utilizamos el protocolo TCP y el puerto 80.

```hcl
ip_protocol = "tcp"
from_port = 80
to_port = 80
cidr_ipv4 = "0.0.0.0/0"
```

### SSH (puerto 22)

Permitimos conexiones SSH únicamente desde la dirección IP pública que definimos (Por ejemplo: La de nuestra casa).

Utilizamos la variable `my_ip` para restringir el acceso.

```hcl
ip_protocol = "tcp"
from_port = 22
to_port = 22
cidr_ipv4 = var.my_ip
```

### ICMP

Permitimos tráfico ICMP únicamente desde el rango CIDR de nuestra VPC.

Utilizamos `-1` en los puertos para permitir todos los tipos y códigos ICMP.

```hcl
ip_protocol = "icmp"
from_port = -1
to_port = -1
cidr_ipv4 = var.vpc_cidr
```

**NOTA:**

Los Security Groups funcionan mediante reglas permisivas. Al no autorizar otras direcciones IP para ICMP, el tráfico ICMP externo queda bloqueado.

## 4.2. Reglas de salida (Outbound)

Permitimos todo el tráfico de salida hacia cualquier dirección IPv4.

Utilizamos `ip_protocol = "-1"` para permitir todos los protocolos.

```hcl
ip_protocol = "-1"
cidr_ipv4 = "0.0.0.0/0"
```

---

# 5. Creación de las instancias EC2

Creamos las instancias EC2 públicas y privadas utilizando el recurso `aws_instance`.

Para automatizar su creación utilizamos `count`, multiplicando el número de instancias por subnet por el número de subnets disponibles.

## 5.1. Instancias públicas

Creamos las instancias públicas utilizando:

- La variable `instance_ami` para seleccionar la imagen de AWS.
- La variable `instance_type` para seleccionar el tipo de instancia.
- `aws_subnet.public` para seleccionar las subnets públicas.
- `aws_security_group.sg_01` para asociar el grupo de seguridad.
- El Key Pair `vockey` para las conexiones SSH.

Utilizamos `count.index % var.subnet_count` para distribuir las instancias entre las subnets públicas disponibles.

## 5.2. Instancias privadas

Repetimos el procedimiento anterior para crear las instancias privadas.

La diferencia principal está en la selección de la subnet, ya que utilizamos `aws_subnet.private` para desplegarlas dentro de las redes privadas.

**NOTA:**

Las instancias privadas no reciben automáticamente una dirección IP pública y no disponen de acceso directo desde Internet.

---

# 6. Creación condicional del bucket S3

Creamos un bucket S3 utilizando el recurso `aws_s3_bucket`.

Para controlar su creación utilizamos la variable `create_s3_bucket` mediante una condición ternaria.

```hcl
count = var.create_s3_bucket ? 1 : 0
```

De esta manera:

- Si `create_s3_bucket` es `true`, Terraform crea un bucket S3.
- Si `create_s3_bucket` es `false`, Terraform no crea ningún bucket.

También utilizamos el identificador de nuestra cuenta de AWS para generar un nombre de bucket único.

**NOTA:**

Los nombres de los buckets S3 deben ser únicos globalmente.

---

# 7. Configuración de Outputs

Creamos el fichero `outputs.tf`, donde definimos los outputs que nos permitirán consultar los resultados del despliegue.

## 7.1. Información de las instancias públicas

Mostramos el identificador de cada instancia pública, junto con su dirección IP pública y privada.

Utilizamos una expresión `for` para recorrer todas las instancias creadas.

## 7.2. Información de las instancias privadas

Repetimos el procedimiento anterior para mostrar el identificador y las direcciones IP de las instancias privadas.

## 7.3. Nombre del bucket S3

Creamos un output para mostrar el nombre del bucket S3.

Utilizamos `try()` para evitar errores cuando el bucket no se haya creado.

Si `create_s3_bucket` es `false`, el output devolverá `null`.

---

# 8. Verificación y despliegue de la infraestructura

Una vez terminada la configuración, ejecutamos los siguientes comandos para comprobar y aplicar los cambios:

```bash
terraform init
terraform validate
terraform plan -var-file="dev.tfvars"
terraform apply -var-file="dev.tfvars"
terraform output
```

- `terraform init` -> Inicializa el proyecto y descarga los proveedores necesarios.
- `terraform validate` -> Comprueba que la configuración de Terraform sea válida.
- `terraform plan` -> Muestra los cambios que Terraform pretende realizar.
- `terraform apply` -> Aplica los cambios y despliega los recursos en AWS.
- `terraform output` -> Para ver el output de las instancias (recomendable por si sale el error 403 de s3 al intentar consultar la configuracion del Object.lock).

---


## 8.1 Prompt del yes

![Terraform yes prompt](assets/pt-1-5_yes_prompt.png)

## 8.2 Resultado después del prompt

![Terraform apply results](assets/pt-1-5_after_prompt.png)

## 8.3 Resultados de Terraform Outputs

![Terraform Outputs](assets/pt-1-5_after_promptShowEC2NetData.png)

# 9. Comprobación de los recursos creados

## 9.1. VPC creada

![VPC](assets/pt1-5_vpc.png)

## 9.2. Subnets creadas

![Subnets](assets/pt-1-5_subnets.png)

## 9.3. Internet Gateway creado

![IGW](assets/pt-1-5_igw.png)

## 9.4. Tabla de rutas pública

![Routing Table](assets/pt-1-5_routing_table.png)

## 9.5. Asociaciones de las subnets públicas

![Subnet Associations](assets/pt-1-5_subnets_association.png)

## 9.6. Security Group creado

![Security Group](assets/pt-1-5_secgroup.png)

## 9.7. Reglas de entrada del Security Group

![Inbound Rules](assets/pt1-5_secgroup_in_rules.png)

## 9.8. Reglas de salida del Security Group

![Outbound Rules](assets/pt1-5_secgroup_out_rules.png)

## 9.9 Instancias EC2

![EC2](assets/pt-1-5_ec2_instances.png)

## 9.10. Bucket S3 creado

![S3 Bucket](assets/pt1-5_s3_bucket.png)

---

# 10. Resultado final

Hemos desplegado una infraestructura de red en AWS mediante Terraform, utilizando variables para parametrizar la configuración y `count` para automatizar la creación de recursos repetitivos.

La infraestructura dispone de:

- Una VPC principal.
- Dos subnets públicas.
- Dos subnets privadas.
- Un Internet Gateway.
- Una tabla de rutas pública.
- Un Security Group con reglas específicas de entrada y salida.
- Dos instancias EC2 públicas.
- Dos instancias EC2 privadas.
- Un bucket S3 cuya creación puede controlarse mediante una variable.

Además, hemos configurado outputs para consultar los identificadores y las direcciones IP de las instancias, así como el nombre del bucket S3 cuando se haya creado.

De esta forma conseguimos automatizar el despliegue de nuestra infraestructura utilizando Terraform y mantener una configuración parametrizada, reutilizable y organizada.
