# Evaluación 3

Este repositorio corresponde al encargo de la evaluación 3 del ramo Ingenieria Devops el cual contiene:

## Infraestructura

El codigo de terraform (terraform/) que contiene:

- Un cluster de EKS
- Una VPC con Internet Gateway, 1 NAT Gateway, 2 subnets publicas y 2 subnets privadas
- Un ALB que servira para consumir los microservicios que estarán en la subnet privada
- Un RDS PostgreSQL que será consumido por los microservicios
- Grupos de seguridad que serviran para el acceso a los microservicios y al RDS

La razon de utilizar terraform es basicamente para agilizar los procesos de despliegue en AWS para dedicarse a la configuración de servicios como el EKS

## Microservicios 

Los microservicios se encuentran en backend/ y contienen 2 microservicios que conusmen una base de datos PostgreSQL. Para ver su funcionamiento localmente existe un docker-compose.yml que contiene los 2 microservicios mas una base de datos PostgreSQL para simular como seria el flujo en produccion. Los microservicios estan hechos en python.

## Monitoreo

### Istio 

### Kiali 




