
#Crear un fitxer provider.tf on es defineixi el proveïdor fent servir la variable region.

provider "aws" {
    region = var.region
}

