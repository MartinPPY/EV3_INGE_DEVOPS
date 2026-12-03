# Evaluación 3 — Ingeniería DevOps (DOY0101)

**Integrantes:** Andrés Romero y Martín Romero

Este repositorio corresponde al encargo de la Evaluación Parcial N° 3 de la asignatura Ingeniería DevOps. Contiene la infraestructura en AWS, dos microservicios en Python desplegados en Kubernetes (EKS) y la configuración de observabilidad usando una malla de servicios con **Istio, Prometheus y Kiali**, complementada con **AWS CloudWatch y Container Insights**.

---

## Documentación y estructura del repositorio

Para facilitar la revisión del proyecto, el repositorio se organiza de la siguiente forma:

| Archivo / Carpeta | Descripción |
|---|---|
| [COMANDOS.md](COMANDOS.md) | Comandos paso a paso para levantar la infraestructura, desplegar los microservicios, generar tráfico, revisar métricas y limpiar todo. |
| [DESPLIEGUE.md](DESPLIEGUE.md) | Evidencia visual paso a paso del despliegue, validación de observabilidad y eliminación de recursos. |
| [OBSERVABILIDAD.md](OBSERVABILIDAD.md) | Documentación de la arquitectura de observabilidad, comparación entre Kiali/Prometheus y CloudWatch, apoyo a la toma de decisiones, declaración de uso de IA y reflexiones individuales. |
| [ANALISIS_TRAFICO_KIALI.md](ANALISIS_TRAFICO_KIALI.md) | Análisis del grafo de Kiali con tráfico real: rutas entre microservicios, latencias, errores y cifrado mTLS. |
| [terraform/](terraform/) | Código de infraestructura como código (IaC) modularizado para AWS. |
| [backend/](backend/) | Código fuente en Python (FastAPI), Dockerfiles y `docker-compose.yml` para pruebas locales. |
| [k8s/](k8s/) | Manifiestos de Kubernetes (namespace `ev3`, deployments, services y exposición de Kiali/Prometheus). |
| [evidencias/](evidencias/) | Capturas de pantalla utilizadas en la documentación. |

---

## Infraestructura

El código en [terraform/](terraform/) despliega toda la base en AWS respetando las restricciones de **AWS Academy Learner Lab** (se reutiliza el rol existente `LabRole`, sin crear roles IAM nuevos):

- Un clúster de **Amazon EKS** (`ev3-eks`) con 3 nodos `t3.large`.
- Una **VPC** con Internet Gateway, 1 NAT Gateway, 2 subredes públicas y 2 subredes privadas (una para los nodos EKS y otra para la base de datos).
- Un **Application Load Balancer (ALB)** público que enruta hacia los microservicios (puerto 80), hacia Kiali (puerto 20001) y hacia Prometheus (puerto 9090) mediante NodePorts fijos.
- Una base de datos **RDS PostgreSQL** consumida por los microservicios.
- Repositorios **Amazon ECR** para subir las imágenes Docker de cada microservicio.
- **Grupos de seguridad (Security Groups)** configurados para el acceso al ALB, a los nodos EKS y a RDS.
- Un módulo de **CloudWatch y Container Insights** (`terraform/modules/cloudwatch`) que activa el add-on `amazon-cloudwatch-observability`, crea los 4 log groups con retención de 7 días, el dashboard `ev3-observability` y alarmas de monitoreo.

La razón de utilizar Terraform fue agilizar y hacer reproducible el despliegue completo en AWS, permitiendo además ejecutar un `terraform destroy` limpio al terminar las pruebas para no dejar recursos consumiendo créditos.

---

## Microservicios

Los microservicios se encuentran en [backend/](backend/) y están desarrollados en Python con FastAPI, conectados a PostgreSQL:

- **`products-service` (puerto `8001`):** gestiona el catálogo de productos y el control de stock.
- **`orders-service` (puerto `8002`):** crea y consulta órdenes; al crear una orden se comunica directamente con `products-service` dentro del clúster para validar el producto y descontar stock.

Para probar su funcionamiento localmente existe un `docker-compose.yml` dentro de `backend/` que levanta ambos microservicios junto a una base de datos PostgreSQL. En EKS se despliegan con los manifiestos de [k8s/](k8s/) dentro del namespace `ev3`, con 2 réplicas por servicio e inyección automática de sidecars de Istio.

---

## Monitoreo y Observabilidad

Para observar el sistema completo combinamos herramientas enfocadas en la **malla de servicios** (tráfico entre microservicios) y herramientas enfocadas en la **infraestructura** (nodos, pods, base de datos y logs). El detalle completo está documentado en [OBSERVABILIDAD.md](OBSERVABILIDAD.md).

### Istio

Istio se instaló con el perfil `minimal` (`istioctl install --set profile=minimal`) para dejar activo `istiod` sin levantar un LoadBalancer adicional fuera de Terraform. El namespace `ev3` tiene la etiqueta `istio-injection=enabled`, lo que inyecta automáticamente un sidecar Envoy en cada pod (dejando los 4 pods en estado `2/2 Running`). De esta forma, Istio captura toda la telemetría del tráfico interno y cifra la comunicación entre `orders-service` y `products-service` usando mTLS sin modificar el código de la aplicación.

### Prometheus

Prometheus se desplegó en el namespace `istio-system` mediante el addon oficial de Istio 1.32.0. Su función es recolectar y almacenar las métricas generadas por los sidecars de Istio (como `istio_requests_total`, tiempos de respuesta y códigos de error). Se utilizó la versión en memoria (sin disco EBS) para evitar dependencias de roles IAM adicionales en AWS Academy, y se expuso mediante el Service `prometheus-public` (NodePort `30084`) conectado al ALB en el puerto `9090`.

### Kiali

Kiali también corre en `istio-system` (addon de Istio 1.32.0) y se conecta a Prometheus para mostrar de forma gráfica el comportamiento de la malla. Se expuso con el Service `kiali-public` (NodePort `30083`) a través del ALB en el puerto `20001/kiali`. Permite visualizar en tiempo real el grafo de tráfico entre los servicios, las peticiones por segundo, la latencia, la tasa de errores y el candado de cifrado mTLS. El análisis detallado de las rutas, latencias y errores observados se encuentra en [ANALISIS_TRAFICO_KIALI.md](ANALISIS_TRAFICO_KIALI.md).

### CloudWatch y Container Insights

La observabilidad de infraestructura se implementó directamente con Terraform (`terraform/modules/cloudwatch`) activando el add-on `amazon-cloudwatch-observability` en EKS, el cual despliega `cloudwatch-agent` y `fluent-bit` en los nodos. Con esto se obtienen:

- Métricas de **CPU, memoria y reinicios** de los nodos EKS y de los pods de `ev3` e `istio-system`.
- **Logs centralizados** de los contenedores en `/aws/containerinsights/ev3-eks/application`, consultables con CloudWatch Logs Insights.
- El **dashboard `ev3-observability`** y **alarmas** configuradas para nodos, pods, RDS y ALB.

### Cómo se complementan

En simple, **Kiali y Prometheus** nos muestran qué está pasando *entre los microservicios* (quién llama a quién, cuánto demora cada ruta y si hay errores), mientras que **CloudWatch** nos muestra la salud de la *infraestructura* (si falta CPU o memoria en nodos/pods, si hay reinicios o qué dicen los logs del contenedor). Usar ambos permite detectar un problema en la malla y confirmar rápidamente si su causa es de código o de recursos. La tabla comparativa completa y los escenarios de toma de decisiones se encuentran en [OBSERVABILIDAD.md](OBSERVABILIDAD.md).

---

## Limpieza y control de costos

Para trabajar de forma responsable dentro del presupuesto de **AWS Academy Learner Lab**, al finalizar las pruebas se eliminan primero los microservicios, Kiali, Prometheus e Istio, y luego toda la infraestructura con `terraform destroy` (incluyendo EKS, nodos EC2, ALB, RDS, NAT Gateway, log groups, dashboard y alarmas). Todos los comandos de limpieza y verificación post-borrado están en la sección 11 de [COMANDOS.md](COMANDOS.md) y sus capturas en [DESPLIEGUE.md](DESPLIEGUE.md).
