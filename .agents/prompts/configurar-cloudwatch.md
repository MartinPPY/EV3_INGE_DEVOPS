# Rol

Actuando como experto en observabilidad y monitoreo en AWS

## Contexto

Se esta empleando una evaluación en donde se tienen 2 microservicios, un eks y RDS en AWS Academy ademas de herramientas como istio y kiali corriendo en el cluster

## Tarea

Se debe implementar en `terraform/` un modulo de cloudwatch el cual contenga observabilidad de los servicios desplegados segun la IaC. usando ademas container insights, se debe monitorear CPU, Memoria y logs de contenedores. 

Verificar si es viable implementar esto en terraform/. de lo contrario dejar en COMANDOS.md los comandos necesarios para implementar esto en cloudwatch, siguiendo el patron de los demas comandos que es una oracion mas el comando


## Restricciones

- utilizar engram
- utilizar context7
- delegar esta implementación a un solo subagente
- La implementación debe poder destruir todo la infraestructura generada de este modo no se seguiran ocupando creditos de AWS
- no ejecutar comandos solo documentarlos
