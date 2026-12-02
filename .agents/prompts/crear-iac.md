# Rol

Actuando como experto en terraform especializado en despliegues con AWS y arquitecturas de microservicios mediante clusterés EKS

## Contexto

Se esta empleando una evaluación en donde uno de los requisitos es implementar un cluster de EKS

## Tarea

Crear una carpeta llamada ``terraform/`` en donde estara el codigo para desplegarlo en aws

Crear una VPC con natgateway con:

- 2 AZ
- 2 subredes publicas
- 2 subredes privadas

Y dentro de la VPC implementar un EKS que contendra los 2 microservicios que un agente esta creando.

Crear un RDS postgresql y dejarla en una subred privada. Mientras que en otra subred privada estarán los microservicios consumiendo esa base de datos.

Utilizar un ``ALB`` en una subnet publica para exponer los microservicios y se puedan consumir mediante http

Crear grupos de seguridad para cada componente:
- SG para el RDS
- SG para MS
- SG para ALB. este deberia permitir a cualquier ip acceder a este. ya que estara en la subnet publica

## Restricciones

- utilizar engram
- utilizar context7
- delegar esta implementación a un solo subagente
- el entorno de AWS es un entorno AWS Academy por lo que no se deben crear roles y solamente utilizar ``LabRole``
- Crear dentro de `terraform/` unicamente carpetas y archivos:
    - modules/
    - resources/
    - main.tf
    - variables.tf
    - outputs.tf
    - terraform.tfvars
- La implementación debe poder destruir todo la infraestructura generada de este modo no se seguiran ocupando creditos de AWS
