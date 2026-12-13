
variable "region" {
    description = ""
    type = string
    default = "us-east-1" 
}

variable "project_name" {
    description = "Nombre del proyecto"
    type = string
    default = "PT1-5-Enric"

}

variable "instance_count" {
    description = "Numero de instancias por subnet"
    type = number
    default = 1
}

variable "subnet_count" {
    description = "Numero de subnets publicas y privadas"
    type = number
    default = 2
}

variable "instance_type" {
    description = "Tipo de instancia EC2"
    type = string
    default = "t3.micro"

}

variable "instance_ami" {
    description = "AMI de AWS para los EC2"
    type = string
    default = "ami-04b938437b69a2c9c"
}

variable "create_s3_bucket" {
    description = "Indica si debemos crear un Bucket S3"
    type = bool
    default = true
}

variable "vpc_cidr" {
    description = "Rango CIDR de la VPC"
    type = string
    default = "10.0.0.0/16"
}

variable "my_ip" {
    description = "Rango CIDR permitido para conexiones SSH"
    type = string
    default = "80.111.124.232/32"
}



/*
Recursos documnetación variables: 
https://docs.lisensiado.com/s/6dea7374-3933-4a91-959d-15703a75b489
https://developer.hashicorp.com/terraform/cloud-docs/variables
*/

