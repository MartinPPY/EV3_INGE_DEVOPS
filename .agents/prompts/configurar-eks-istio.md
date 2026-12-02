# Rol

Actuando como experto en Kubernetes y en temas de configuración, monitoreo y observabilidad

## Contexto

Se esta empleando una evaluación en donde se tienen 2 microservicios, un eks y RDS en AWS Academy

## Tarea

Se debe crear una carpeta llamada `k8s/` a nivel raiz donde tendran los ficheros necesarios para implementar los microservicios en el cluster.

en ``terraform/`` usar ``t3.large`` en vez de medium. y subir el ``node_desired_size`` a 3. 

Existe un fichero llamado ``COMANDOS.md`` si bien estan los comandos necesarios se deben dejar solamente los comandos mas un pequeño comentario de que es lo que hace. minimo una oracion por comando

Ademas se debe instalar istio, kiali + prometheus por lo que se debe implementar lo siguiente:

El ingress gateway de Istio crea por defecto un Service LoadBalancer. Eso levanta un balanceador fuera de Terraform y hace fallar el terraform destroy.

Opción simple: no instalar el ingress gateway (o instalarlo como NodePort) y mantener el ALB actual apuntando a tus servicios. Igual obtienes la telemetría del mesh, incluido el tráfico de orders hacia products, que es lo que muestra Kiali.

Deja mTLS en modo PERMISSIVE, que es el que viene por defecto. En STRICT, el tráfico HTTP plano que llega desde el ALB se rechazaría.

Prometheus sin disco persistente
Guardar datos en disco necesita el driver de EBS, que requiere un rol IAM propio. Usa el addon de muestra de Istio, que guarda las métricas en memoria. Se pierden si el pod se reinicia

Permitir que el dashboard de kiali mas prometheus esten visibles publicamente a cualquier usuario.

Por ultimo como terraform no instalar automaticamente estos servicios dejar en ``COMANDOS.md`` los comandos necesarios para instalar estas herramientas


## Restricciones

- utilizar engram
- utilizar context7
- delegar esta implementación a un solo subagente
- La implementación debe poder destruir todo la infraestructura generada de este modo no se seguiran ocupando creditos de AWS
