
/*
### Mostramos la información de las instancias públicas ###

output "public_instances" -> Mostramos la información de las instancias EC2 públicas.

  id -> Identificador de la instancia.
  public_ip -> Dirección IP pública de la instancia.
  private_ip -> Dirección IP privada de la instancia.

  Utilizamos un for para recorrer todas las instancias públicas creadas.
*/

output "public_instances" {
  description = "Información de las instancias EC2 públicas."

  value = [
    for instance in aws_instance.public : {
      id         = instance.id
      public_ip  = instance.public_ip
      private_ip = instance.private_ip
    }
  ]
}


/*
### Mostramos la información de las instancias privadas ###

output "private_instances" -> Mostramos la información de las instancias EC2 privadas.

  id -> Identificador de la instancia.
  public_ip -> Dirección IP pública de la instancia, si dispone de ella.
  private_ip -> Dirección IP privada de la instancia.

  Utilizamos un for para recorrer todas las instancias privadas creadas.
*/

output "private_instances" {
  description = "Información de las instancias EC2 privadas."

  value = [
    for instance in aws_instance.private : {
      id         = instance.id
      public_ip  = instance.public_ip
      private_ip = instance.private_ip
    }
  ]
}


/*
### Mostramos el nombre del bucket S3 ###

output "s3_bucket_name" -> Mostramos el nombre del bucket S3 creado.

  try() -> Intenta obtener el nombre del bucket.
  Si el bucket no existe porque create_s3_bucket es false, devuelve null.

  *NOTA*
  Utilizamos [0] porque hemos creado el bucket mediante count.
*/

output "s3_bucket_name" {
  description = "Nombre del bucket S3 creado, si existe."

  value = try(aws_s3_bucket.bucket[0].bucket, null)
}
