# Despliegue de entorno

Este documento corresponde a realizar el paso a paso para desplegar el entorno creado segun [README.md](README.md).
para este despliegue se utilizarán todos los comandos que estan en [COMANDOS.md](COMANDOS.md), ademas incluira una carpeta de evidencias en **[evidencias/](evidencias/)**

## Desplegar en terraform

Una vez obtenido las credenciales de AWS, realizar terraform apply para levantar la infraestructura, junto con cloudwatch para monitorear aspectos como la CPU, RAM y logs de contenedores

![Despliegue con Terraform](evidencias/despliegue-terraform.png)

## Configuración del cluster de EKS

Conectar el contexto del cluster de aws a nuestro kubeconfig local

![Configuración de EKS](evidencias/config-eks.png)

## Subir las imagenes al ECR

Subir las imagenes de los microservicios al ECR que creamos

### autenticar docker contra ecr

![Autenticar Docker contra ECR](evidencias/autenticar-ecr.png)

### Construccion y subida de imagenes a ecr

![Construir microservicio](evidencias/construir-microservicio.png)

![Subir microservicios a ECR](evidencias/subir-microservicios.png)

## Instalación de Istio, Prometheus y Kiali

![Instalación de Istio](evidencias/instalacion-istio.png)

![Instalación de Prometheus y Kiali](evidencias/instalacion-prometheus-kiali.png)

![Verificar instalación](evidencias/verificar-instalacion.png)

## Desplegar microservicios con sidecars de istio

### Desplegar microservicios al cluster

![Desplegar microservicios en EKS](evidencias/subir-microservicios-eks.png)

### Secretos que leeran los microservicios

![Crear secretos](evidencias/crear-secretos.png)

### Asignar imagenes a los pods

![Microservicios en pods](evidencias/microservicios-pods.png)

![Rollout exitoso](evidencias/rollout-success.png)

## Verificar istio mas los sidecars

![Validación parte 1](evidencias/validacion-part1.png)

![Validación parte 2](evidencias/validacion-part2.png)

## Verificar que kiali funciona

Con estas herramientas podemos evidenciar como se estan comunicando los microservicios a traves de un services mesh, para comprobar la tasa de errores, latencia y cifrado cuando los microserviciso se comunican entre si

![Evidencia Kiali](evidencias/evidencia_kiali.png)

## Evidencia de cloudwatch

Al tener cloudwatch habilitado podemos monitorear la infraestructura general que tenemos en AWS, para verificar la salud del cluster de EKS, incorporar alarmas cuando la CPU o RAM esta alta

![Evidencia CloudWatch 1](evidencias/ev-cloudwatch1.png)

![Evidencia CloudWatch 2](evidencias/ev-cloudwatch2.png)

![Evidencia CloudWatch 3](evidencias/ev-cloudwatch3.png)

## Limpieza de recursos

![Borrar microservicios, Kiali y Prometheus](evidencias/borrar-microservicios-kiali-prometheus.png)

![Borrar Istio](evidencias/borrar-istio.png)

![Borrar infraestructura](evidencias/borrar-iac.png)
