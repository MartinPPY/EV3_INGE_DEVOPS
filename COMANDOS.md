# Despliegue de microservicios en EKS con Istio, Kiali, Prometheus y CloudWatch (ev3)

Reemplaza los marcadores antes de ejecutar cada comando:

- `<ACCOUNT_ID>`: ID de la cuenta AWS (paso 0).
- `<ALB_DNS>`: host del output `alb_dns_name`, sin `http://` (paso 1).
- `<RDS_ENDPOINT>`: output `rds_endpoint` (paso 1).
- `<DB_PASSWORD>`: valor de `db_password` en `terraform/terraform.tfvars`.

## 0. Prerrequisitos

```powershell
# Muestra la versión de Terraform; se requiere 1.10 o superior.
terraform version

# Muestra la versión del cliente kubectl sin conectarse a ningún clúster.
kubectl version --client

# Comprueba que Docker Desktop está corriendo y responde.
docker version

# Muestra el ID de la cuenta AWS (<ACCOUNT_ID>) y confirma que las credenciales de AWS Academy siguen vigentes.
aws sts get-caller-identity --query Account --output text

# Abre terraform.tfvars para cambiar db_password (mínimo 8 caracteres, sin /, @, " ni espacios).
notepad terraform/terraform.tfvars
```

## 1. Infraestructura con Terraform

```powershell
# Descarga el provider de AWS e inicializa el directorio de Terraform.
terraform -chdir=terraform init

# Valida la sintaxis y la configuración de todos los módulos de Terraform.
terraform -chdir=terraform validate

# Previsualiza la infraestructura a crear: VPC, EKS, RDS, ALB, ECR, CloudWatch y Container Insights.
terraform -chdir=terraform plan

# Crea VPC, EKS (3 nodos t3.large), RDS, ALB, ECR, CloudWatch y Container Insights; tarda unos 15-20 minutos.
terraform -chdir=terraform apply

# Muestra los outputs: alb_dns_name, kiali_url, prometheus_url, rds_endpoint y las URLs de CloudWatch.
terraform -chdir=terraform output
```

## 2. Conectar kubectl al clúster

```powershell
# Agrega el contexto del clúster ev3-eks al kubeconfig local.
aws eks update-kubeconfig --region us-east-1 --name ev3-eks

# Lista los nodos; deben aparecer 3 nodos en estado Ready.
kubectl get nodes
```

## 3. Construir y subir las imágenes a ECR

```powershell
# Autentica Docker contra el registro ECR de la cuenta.
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com

# Construye la imagen de products-service para x86_64, la arquitectura de los nodos.
docker build --platform linux/amd64 -t <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/ev3/products-service:latest backend/products-service

# Sube la imagen de products-service a ECR.
docker push <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/ev3/products-service:latest

# Construye la imagen de orders-service para x86_64.
docker build --platform linux/amd64 -t <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/ev3/orders-service:latest backend/orders-service

# Sube la imagen de orders-service a ECR.
docker push <ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/ev3/orders-service:latest
```

## 4. Instalar Istio, Prometheus y Kiali

```powershell
# Crea una carpeta fuera del proyecto para el release de Istio.
mkdir C:\istio

# Descarga Istio 1.32.0 para Windows (compatible con Kubernetes 1.36).
curl.exe -L -o C:\istio\istio.zip https://github.com/istio/istio/releases/download/1.32.0/istio-1.32.0-win.zip

# Descomprime el release, que incluye istioctl.
Expand-Archive C:\istio\istio.zip -DestinationPath C:\istio

# Instala solo istiod (perfil minimal): sin ingress gateway ni Service LoadBalancer, y mTLS en PERMISSIVE.
C:\istio\istio-1.32.0\bin\istioctl.exe install --set profile=minimal -y

# Instala el Prometheus de muestra, que guarda las métricas en memoria (sin disco EBS).
kubectl apply -f https://raw.githubusercontent.com/istio/istio/1.32.0/samples/addons/prometheus.yaml

# Instala el Kiali de muestra (acceso anónimo), que lee las métricas de Prometheus.
kubectl apply -f https://raw.githubusercontent.com/istio/istio/1.32.0/samples/addons/kiali.yaml

# Lista los pods de istio-system; istiod, prometheus y kiali deben quedar en Running.
kubectl -n istio-system get pods
```

## 5. Desplegar los microservicios con sidecars

```powershell
# Aplica todo k8s/: namespace ev3 con istio-injection=enabled, microservicios y Services públicos de Kiali/Prometheus.
kubectl apply -R -f k8s/

# Crea el secret con las credenciales de RDS que leen ambos microservicios.
kubectl -n ev3 create secret generic db-credentials --from-literal=POSTGRES_HOST=<RDS_ENDPOINT> --from-literal=POSTGRES_PORT=5432 --from-literal=POSTGRES_DB=microservices_db --from-literal=POSTGRES_USER=microservices_user --from-literal=POSTGRES_PASSWORD=<DB_PASSWORD>

# Asigna a products-service su imagen de ECR, lo que reinicia sus pods.
kubectl -n ev3 set image deployment/products-service products-service=<ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/ev3/products-service:latest

# Asigna a orders-service su imagen de ECR, lo que reinicia sus pods.
kubectl -n ev3 set image deployment/orders-service orders-service=<ACCOUNT_ID>.dkr.ecr.us-east-1.amazonaws.com/ev3/orders-service:latest

# Espera a que products-service termine su despliegue.
kubectl -n ev3 rollout status deployment/products-service --timeout=180s

# Espera a que orders-service termine su despliegue.
kubectl -n ev3 rollout status deployment/orders-service --timeout=180s
```

## 6. Verificar Istio y los sidecars

```powershell
# Muestra los labels del namespace; debe incluir istio-injection=enabled.
kubectl get namespace ev3 --show-labels

# Lista los pods de ev3; cada uno debe mostrar READY 2/2 (app + istio-proxy).
kubectl -n ev3 get pods

# Muestra los contenedores de cada pod; debe aparecer istio-proxy junto a la app.
kubectl -n ev3 get pods -o custom-columns=POD:.metadata.name,CONTAINERS:.spec.containers[*].name

# Muestra que cada sidecar está sincronizado con istiod.
C:\istio\istio-1.32.0\bin\istioctl.exe proxy-status

# Analiza la configuración del mesh en ev3; no debe reportar errores.
C:\istio\istio-1.32.0\bin\istioctl.exe analyze -n ev3

# Muestra los Services NodePort de ev3 (30081 y 30082).
kubectl -n ev3 get svc

# Muestra los Services públicos kiali-public (30083) y prometheus-public (30084).
kubectl -n istio-system get svc
```

## 7. Pruebas a través del ALB

```powershell
# Lista los productos (vacío en una BD nueva).
Invoke-RestMethod http://<ALB_DNS>/products

# Crea el producto con id 1 y stock 10.
Invoke-RestMethod -Method Post -Uri http://<ALB_DNS>/products -ContentType application/json -Body '{"sku":"LAP-001","name":"Laptop Pro 14","price":1299.99,"stock":10}'

# Crea el producto con id 2 y stock 100, que se usa para generar tráfico.
Invoke-RestMethod -Method Post -Uri http://<ALB_DNS>/products -ContentType application/json -Body '{"sku":"MOU-002","name":"Mouse Ergonomico","price":49.5,"stock":100}'

# Crea una orden: orders-service llama a products-service dentro del mesh y descuenta stock.
Invoke-RestMethod -Method Post -Uri http://<ALB_DNS>/orders -ContentType application/json -Body '{"customer_name":"Maria Gonzalez","product_id":1,"quantity":3}'

# Consulta el producto 1; su stock debe haber bajado a 7.
Invoke-RestMethod http://<ALB_DNS>/products/1

# Lista las órdenes creadas.
Invoke-RestMethod http://<ALB_DNS>/orders

# Crea 20 órdenes para generar tráfico orders-service -> products-service visible en Kiali.
1..20 | ForEach-Object { Invoke-RestMethod -Method Post -Uri http://<ALB_DNS>/orders -ContentType application/json -Body '{"customer_name":"Carga","product_id":2,"quantity":1}' }
```

## 8. Kiali y Prometheus

```powershell
# Abre Kiali en el navegador; en Traffic Graph, namespace ev3, se ve orders-service -> products-service.
Start-Process http://<ALB_DNS>:20001/kiali

# Abre Prometheus en el navegador.
Start-Process http://<ALB_DNS>:9090

# Consulta en Prometheus las métricas de peticiones registradas por los sidecars.
curl.exe "http://<ALB_DNS>:9090/api/v1/query?query=istio_requests_total"
```

## 9. Observabilidad: CloudWatch y Container Insights

```powershell
# Verifica que el add-on amazon-cloudwatch-observability está ACTIVE en el clúster ev3-eks.
aws eks describe-addon --region us-east-1 --cluster-name ev3-eks --addon-name amazon-cloudwatch-observability --query 'addon.{Status:status,Version:addonVersion,Issues:health.issues}' --output table

# Lista los pods de cloudwatch-agent y fluent-bit en el namespace amazon-cloudwatch.
kubectl -n amazon-cloudwatch get pods -o wide

# Lista los 4 log groups de Container Insights, su retención en días y los bytes almacenados.
aws logs describe-log-groups --region us-east-1 --log-group-name-prefix /aws/containerinsights/ev3-eks --query 'logGroups[].{Name:logGroupName,RetentionDays:retentionInDays,StoredBytes:storedBytes}' --output table

# Lista las métricas de CPU y memoria publicadas en el namespace ContainerInsights para ev3-eks.
aws cloudwatch list-metrics --region us-east-1 --namespace ContainerInsights --dimensions Name=ClusterName,Value=ev3-eks --query "Metrics[?contains(MetricName, 'cpu') || contains(MetricName, 'memory')].MetricName" --output text

# Consulta puntos recientes de node_cpu_utilization del clúster en los últimos 30 minutos.
aws cloudwatch get-metric-statistics --region us-east-1 --namespace ContainerInsights --metric-name node_cpu_utilization --dimensions Name=ClusterName,Value=ev3-eks --start-time ((Get-Date).ToUniversalTime().AddMinutes(-30).ToString("yyyy-MM-ddTHH:mm:ssZ")) --end-time ((Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")) --period 60 --statistics Average --output table

# Consulta puntos recientes de node_memory_utilization del clúster en los últimos 30 minutos.
aws cloudwatch get-metric-statistics --region us-east-1 --namespace ContainerInsights --metric-name node_memory_utilization --dimensions Name=ClusterName,Value=ev3-eks --start-time ((Get-Date).ToUniversalTime().AddMinutes(-30).ToString("yyyy-MM-ddTHH:mm:ssZ")) --end-time ((Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")) --period 60 --statistics Average --output table

# Lanza una consulta en CloudWatch Logs Insights sobre los logs recientes de products-service y orders-service en ev3.
$QUERY_ID = aws logs start-query --region us-east-1 --log-group-name /aws/containerinsights/ev3-eks/application --start-time ([DateTimeOffset]::UtcNow.AddMinutes(-30).ToUnixTimeSeconds()) --end-time ([DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) --query-string "fields @timestamp, kubernetes.pod_name, kubernetes.container_name, log | filter kubernetes.namespace_name = 'ev3' | sort @timestamp desc | limit 20" --query queryId --output text

# Muestra los resultados de la consulta de CloudWatch Logs Insights iniciada en el comando anterior.
aws logs get-query-results --region us-east-1 --query-id $QUERY_ID --output json

# Consulta el estado actual de todas las alarmas CloudWatch del proyecto ev3.
aws cloudwatch describe-alarms --region us-east-1 --alarm-name-prefix ev3- --query 'MetricAlarms[].{Alarm:AlarmName,State:StateValue,Metric:MetricName}' --output table

# Obtiene y muestra la URL del dashboard principal de observabilidad en CloudWatch.
$CW_DASHBOARD_URL = terraform -chdir=terraform output -raw cloudwatch_dashboard_url; $CW_DASHBOARD_URL

# Obtiene y muestra la URL directa de Container Insights para EKS en CloudWatch.
$CW_INSIGHTS_URL = terraform -chdir=terraform output -raw cloudwatch_container_insights_url; $CW_INSIGHTS_URL

# Abre el dashboard principal de observabilidad en CloudWatch en el navegador.
Start-Process $CW_DASHBOARD_URL

# Abre la vista de Container Insights para el clúster EKS en el navegador.
Start-Process $CW_INSIGHTS_URL

# Contingencia: activa manualmente el add-on amazon-cloudwatch-observability (sin auto-instrumentación de Application Signals) si una sesión de Academy requiere hacerlo fuera de Terraform.
aws eks create-addon --region us-east-1 --cluster-name ev3-eks --addon-name amazon-cloudwatch-observability --resolve-conflicts OVERWRITE --configuration-values '{\"manager\":{\"applicationSignals\":{\"autoMonitor\":{\"monitorAllServices\":false}}}}'

# Contingencia: revisa los últimos logs de cloudwatch-agent si no aparecen métricas en ContainerInsights.
kubectl -n amazon-cloudwatch logs daemonset/cloudwatch-agent --tail=50

# Contingencia: revisa los últimos logs de fluent-bit si no llegan logs de contenedores a CloudWatch Logs.
kubectl -n amazon-cloudwatch logs daemonset/fluent-bit --tail=50
```

## 10. Troubleshooting

```powershell
# Describe los pods de ev3 para ver ImagePullBackOff, probes fallando o errores de inyección.
kubectl -n ev3 describe pods

# Muestra los últimos logs de orders-service.
kubectl -n ev3 logs deployment/orders-service -c orders-service --tail=50

# Muestra los logs del sidecar de orders-service (llamadas salientes a products-service).
kubectl -n ev3 logs deployment/orders-service -c istio-proxy --tail=50

# Lista los eventos del namespace ordenados por fecha.
kubectl -n ev3 get events --sort-by=.lastTimestamp

# Muestra el estado de los targets del ALB para products-service; deben estar healthy.
aws elbv2 describe-target-health --target-group-arn (aws elbv2 describe-target-groups --names ev3-products-service --query 'TargetGroups[0].TargetGroupArn' --output text)

# Muestra los logs de Kiali si el dashboard no carga o no ve a Prometheus.
kubectl -n istio-system logs deployment/kiali --tail=50
```

## 11. Limpieza (para no consumir créditos)

```powershell
# Borra los microservicios, el namespace ev3 y los Services públicos de Kiali/Prometheus.
kubectl delete -R -f k8s/ --ignore-not-found

# Borra el addon de Kiali.
kubectl delete -f https://raw.githubusercontent.com/istio/istio/1.32.0/samples/addons/kiali.yaml --ignore-not-found

# Borra el addon de Prometheus.
kubectl delete -f https://raw.githubusercontent.com/istio/istio/1.32.0/samples/addons/prometheus.yaml --ignore-not-found

# Desinstala istiod y todos los recursos de Istio del clúster.
C:\istio\istio-1.32.0\bin\istioctl.exe uninstall --purge -y

# Borra el namespace istio-system, que istioctl no elimina.
kubectl delete namespace istio-system

# Destruye toda la infraestructura creada por Terraform; tarda unos 10-15 minutos.
terraform -chdir=terraform destroy

# Comprueba que no queden log groups remanentes en /aws/containerinsights/ev3-eks.
aws logs describe-log-groups --region us-east-1 --log-group-name-prefix /aws/containerinsights/ev3-eks --query 'logGroups[].logGroupName' --output text

# Borra cualquier log group remanente de /aws/containerinsights/ev3-eks si Fluent Bit recreó alguno durante el apagado.
aws logs describe-log-groups --region us-east-1 --log-group-name-prefix /aws/containerinsights/ev3-eks --query 'logGroups[].logGroupName' --output text | ForEach-Object { $_ -split '\s+' } | Where-Object { $_ } | ForEach-Object { aws logs delete-log-group --region us-east-1 --log-group-name $_ }

# Comprueba que no queden dashboards del proyecto ev3 en CloudWatch.
aws cloudwatch list-dashboards --region us-east-1 --dashboard-name-prefix ev3- --query 'DashboardEntries[].DashboardName' --output text

# Comprueba que no queden alarmas del proyecto ev3 en CloudWatch.
aws cloudwatch describe-alarms --region us-east-1 --alarm-name-prefix ev3- --query 'MetricAlarms[].AlarmName' --output text

# Lista los clústeres EKS; no debe aparecer ev3-eks.
aws eks list-clusters --output text

# Lista los balanceadores; no debe quedar ev3-alb.
aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName' --output text

# Lista las instancias RDS; no debe quedar ninguna del proyecto.
aws rds describe-db-instances --query 'DBInstances[].DBInstanceIdentifier' --output text

# Lista los NAT Gateways activos; no debe quedar ninguno.
aws ec2 describe-nat-gateways --filter Name=state,Values=available --query 'NatGateways[].NatGatewayId' --output text

# Borra la carpeta de Istio descargada.
Remove-Item -Recurse -Force C:\istio
```
