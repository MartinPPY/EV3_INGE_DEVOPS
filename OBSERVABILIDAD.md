# Documentación de observabilidad

Este documento explica cómo quedó armada la observabilidad del proyecto de la Evaluación 3. Los microservicios (`products-service` y `orders-service`) corren en un clúster EKS dentro del namespace `ev3`. Para monitorearlos usamos dos enfoques que se complementan: la malla de servicios con Istio, Prometheus y Kiali, y la infraestructura con CloudWatch Container Insights. Todas las capturas están en la carpeta [evidencias/](evidencias/).

---

## 1. Arquitectura de observabilidad: componentes y su función

| Componente | Dónde corre | Qué observa | Cómo se instala |
|---|---|---|---|
| Istio (istiod + sidecar Envoy) | Namespace `istio-system` y un sidecar dentro de cada pod de `ev3` | Todo el tráfico entre `products-service` y `orders-service`: peticiones, latencia, errores y cifrado | `istioctl install --set profile=minimal` |
| Prometheus | Namespace `istio-system` | Guarda las métricas que generan los sidecars (por ejemplo `istio_requests_total`) | Manifiesto de addons de Istio 1.32.0 |
| Kiali | Namespace `istio-system` | Dibuja el grafo de tráfico de la malla usando los datos de Prometheus | Manifiesto de addons de Istio 1.32.0 |
| CloudWatch Container Insights | Add-on `amazon-cloudwatch-observability` en el namespace `amazon-cloudwatch` | CPU y memoria de nodos y pods, reinicios de contenedores | Terraform (`modules/cloudwatch`) |
| CloudWatch Logs | Grupos `/aws/containerinsights/ev3-eks/...` | Logs de los contenedores de los microservicios | Lo envía el agente del add-on |
| Dashboard y alarmas de CloudWatch | CloudWatch | Vista unificada `ev3-observability` y alarmas de CPU, memoria y reinicios | Terraform (`modules/cloudwatch`) |

Kiali y Prometheus se exponen hacia afuera mediante Services `kiali-public` (puerto 30083) y `prometheus-public` (puerto 30084), que son consumidos por el ALB en los puertos 20001 y 9090.

---

## 2. Instalación y verificación de Istio

| Paso | Qué se hizo | Evidencia | Resultado observado |
|---|---|---|---|
| Instalación de Istio | Se instaló con el perfil `minimal`, que deja solo istiod, sin ingress gateway | ![Instalación de Istio](evidencias/instalacion-istio.png) | Aparecen "Istio core installed", "Istiod installed" e "Installation complete" |
| Namespace con inyección automática | El namespace `ev3` se creó con la etiqueta `istio-injection=enabled` | ![Etiqueta del namespace](evidencias/validacion-part1.png) | `kubectl get namespace ev3 --show-labels` muestra la etiqueta de inyección |
| Pods con sidecar | Se desplegaron los dos microservicios con 2 réplicas cada uno | ![Pods con sidecar](evidencias/validacion-part1.png) | Los 4 pods aparecen en `2/2 Running` con 0 reinicios, o sea aplicación más `istio-proxy` |
| Sincronización de los proxies | Se ejecutó `istioctl proxy-status` | ![Proxy status](evidencias/validacion-part2.png) | Los 4 proxies están suscritos a istiod 1.32.0 con CDS, LDS, EDS y RDS |
| Análisis de configuración | Se ejecutó `istioctl analyze -n ev3` | ![Istioctl analyze](evidencias/validacion-part2.png) | El resultado fue "No validation issues found" |
| Despliegue de los microservicios | Se aplicaron los manifiestos de `k8s/`, se creó el secret de la base de datos y se asignaron las imágenes desde ECR | ![Rollout exitoso](evidencias/rollout-success.png) | Los dos deployments terminaron el rollout correctamente |

---

## 3. Métricas del tráfico de la malla con Prometheus y Kiali

| Paso | Qué se hizo | Evidencia | Resultado observado |
|---|---|---|---|
| Instalación de Prometheus y Kiali | Se aplicaron los manifiestos de addons de Istio 1.32.0 | ![Instalación de Prometheus y Kiali](evidencias/instalacion-prometheus-kiali.png) | Se crearon sus service accounts, configmaps, roles, services y deployments |
| Estado de los pods de observabilidad | Se revisaron los pods de `istio-system` | ![Pods de istio-system](evidencias/verificar-instalacion.png) | `istiod`, `kiali` y `prometheus` quedaron en `Running` con 0 reinicios |
| Exposición de las herramientas | Se revisaron los Services de `istio-system` | ![Services de istio-system](evidencias/validacion-part2.png) | `kiali-public` (20001:30083) y `prometheus-public` (9090:30084) como NodePort |
| Tráfico entre microservicios | Se generaron órdenes en `orders-service`, que consulta a `products-service` dentro de la malla | ![Kiali](evidencias/evidencia_kiali.png) | Kiali muestra a `orders-service` llamando a `products-service` con un candado (mTLS), unos 0.15 rps desde `orders-service` y 0.4 rps desde el ALB (aparece como "unknown") |
| Latencia y estado del servicio | Se revisó el detalle de `products-service` en Kiali, namespace `ev3`, últimos 5 minutos | ![Kiali](evidencias/evidencia_kiali.png) | El servicio figura como Healthy, modo Sidecar, con 0.55 rps y 48 ms de latencia |

---

## 4. Monitoreo de CPU y memoria con CloudWatch Container Insights

| Nivel | Qué se mide | Evidencia | Resultado observado |
|---|---|---|---|
| Nodos del clúster | CPU y memoria de los 3 nodos EKS y el promedio del clúster | ![CPU y memoria de nodos](evidencias/ev-cloudwatch1.png) | La CPU de los nodos se mantuvo muy baja, alrededor de 2.5% a 4% en el punto consultado (12:47 UTC), y la memoria también con valores bajos |
| Pods de los microservicios | CPU y memoria de `orders-service` y `products-service`, como porcentaje y como porcentaje sobre el límite | ![CPU y memoria de pods](evidencias/ev-cloudwatch2.png) | La CPU de los pods llegó a un máximo de 3.58% y la memoria sobre el límite a 26.14%, con un salto cuando empezó el tráfico |
| Istio y Kiali | CPU, memoria y reinicios del namespace `istio-system` | ![Panel de microservicios e Istio](evidencias/ev-cloudwatch2.png) | El dashboard tiene paneles aparte para `istio-system`, memoria working set y reinicios de contenedores |
| Alarmas | Alarmas de CPU y memoria de nodos y pods, reinicios de contenedores, RDS y ALB | Definidas en Terraform (`modules/cloudwatch/main.tf`) | Cada alarma tiene un umbral configurable por variable |

---

## 5. Logs de contenedores en CloudWatch Logs

| Campo del log | Para qué sirve | Evidencia | Resultado observado |
|---|---|---|---|
| `@timestamp` | Ubicar el momento exacto del evento | ![Logs de contenedores](evidencias/ev-cloudwatch3.png) | Los registros son del 2026-12-02 alrededor de las 13:43 UTC |
| `kubernetes.pod_name` | Saber qué réplica generó el log | ![Logs de contenedores](evidencias/ev-cloudwatch3.png) | Se ven las dos réplicas de `orders-service` y las dos de `products-service` |
| `kubernetes.container_name` | Distinguir el contenedor de la aplicación del resto | ![Logs de contenedores](evidencias/ev-cloudwatch3.png) | Los logs corresponden a los contenedores `orders-service` y `products-service` |
| `log` | Contenido del mensaje de la aplicación | ![Logs de contenedores](evidencias/ev-cloudwatch3.png) | Se ven peticiones `GET /health` con respuesta `200 OK`, que son los health checks del ALB |

El panel "Logs Recientes — Microservicios (ev3)" usa una consulta de CloudWatch Logs Insights filtrada por el namespace `ev3`.

---

## 6. Comparación entre Kiali con Prometheus y CloudWatch

| Aspecto | Kiali y Prometheus | CloudWatch Container Insights |
|---|---|---|
| Nivel que observa | La malla de servicios: cómo se comunican los microservicios | La infraestructura: nodos, pods y contenedores |
| Qué muestra | Grafo de dependencias, peticiones por segundo, latencia, tasa de errores y cifrado mTLS | CPU, memoria, reinicios y logs |
| Origen de los datos | Los sidecars Envoy de Istio | El agente de CloudWatch y Fluent Bit en cada nodo |
| Pregunta que responde | Quién le habla a quién, qué tan rápido responde y si hay errores | Cuánto recurso usa cada pieza y si algo se está quedando sin capacidad |
| Qué no ve | El consumo de recursos de nodos y pods | Las llamadas entre servicios ni su latencia |
| Alertas | No configuradas en este proyecto | Alarmas de CloudWatch sobre CPU, memoria, reinicios, RDS y ALB |
| Persistencia | Prometheus guarda las métricas en memoria, se pierden al reiniciar el pod | Métricas y logs quedan almacenados en AWS |
| Acceso | Por el ALB en los puertos 20001 y 9090 | Por la consola de AWS CloudWatch |

---

## 7. Cómo la observabilidad apoya la toma de decisiones

| Situación que se podría detectar | Herramienta | Evidencia relacionada | Decisión técnica |
|---|---|---|---|
| Sube la latencia de `products-service` en el grafo | Kiali y Prometheus | ![Kiali](evidencias/evidencia_kiali.png) | Revisar los logs del servicio y su consulta a la base de datos antes de tocar la infraestructura |
| Aparecen errores en la comunicación entre `orders-service` y `products-service` | Kiali | ![Kiali](evidencias/evidencia_kiali.png) | Revisar el sidecar y los logs de ambos servicios para saber de dónde viene la falla |
| La CPU o memoria de los nodos se acerca a los umbrales | CloudWatch (dashboard y alarmas) | ![CPU y memoria de nodos](evidencias/ev-cloudwatch1.png) | Aumentar el tamaño del node group o cambiar el tipo de instancia |
| Un pod usa mucha memoria respecto de su límite | CloudWatch (métricas de pods) | ![CPU y memoria de pods](evidencias/ev-cloudwatch2.png) | Ajustar los `requests` y `limits` en el manifiesto del microservicio |
| Un contenedor se reinicia o falla | CloudWatch (reinicios y logs) | ![Logs de contenedores](evidencias/ev-cloudwatch3.png) | Buscar la causa en los logs del contenedor antes de volver a desplegar |
| Se quiere confirmar que la comunicación entre servicios está cifrada | Kiali | ![Kiali](evidencias/evidencia_kiali.png) | Mantener mTLS activo, ya que Kiali muestra el candado en la conexión |

En la práctica usamos las dos herramientas juntas: Kiali y Prometheus indican qué servicio tiene el problema, y CloudWatch indica si el problema viene de falta de recursos o de errores dentro del contenedor.

---

## 8. Declaración de IA y reflexiones individuales

### Declaración de uso de IA

| Aspecto | Detalle |
|---|---|
| Herramienta utilizada | Antigravity |
| Forma de uso | Controlada y para tareas específicas, no para hacer el proyecto completo |
| Tareas en que se usó | Apoyo en la generación de los backends, el código de Terraform, la configuración de EKS con Istio y la configuración de CloudWatch. Los prompts quedaron guardados en `.agents/prompts/` |
| Supervisión | Revisamos lo que la herramienta iba haciendo y leímos cada respuesta antes de aceptarla |
| Validación | Los cambios se probaron en el entorno de AWS Academy y las evidencias de este documento corresponden a ejecuciones reales |
| Responsabilidad | Entendemos el código y la configuración entregados y podemos explicarlos |

### Reflexiones individuales

 Reflexión personal.

| Integrante | Reflexión |
|---|---|
| Martin Romero  | Durante esta evaluación aprendí como a configurar un cluster de EKS en AWS y poder administrarlo mediante herramientas como kubectl, istioctl y otras herramientas para monitorear como cloudwatch |
| Andres Romero | Mi reflexion respecto al proyecto es decir que fue desafio interesante esto de aplicar nuevas tecnologias como kiali, Istio, Prometheus etc, ya que permite ampliar el stack con cual se pueda trabajar, por otro lado, si bien es cierto hubo algunos problemas al implementar la instancia ya que estas tecnologia son totalmente nuevas para mi pero se pudo sacar adelante y entender los errores. por otro lado el trabajo colaborativo fue escencial ya que pudimos llevar a buen termino la evalucacion |
