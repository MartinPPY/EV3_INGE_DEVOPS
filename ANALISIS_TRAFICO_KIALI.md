# Análisis del tráfico en Kiali: rutas, latencias y errores

En este documento mostramos el grafo de Kiali con tráfico real entre los microservicios y explicamos con palabras simples qué rutas siguen las peticiones, cuánto demoran y si hubo errores. El tráfico se generó contra el ALB usando los comandos de la sección 7 de [COMANDOS.md](COMANDOS.md), que crean productos y órdenes, incluyendo 20 órdenes seguidas para tener movimiento visible.

---

## 1. Captura del grafo con tráfico real

| Dato de la captura | Detalle |
|---|---|
| Herramienta | Kiali, accedido por el ALB en el puerto 20001 |
| Namespace | `ev3` |
| Rango de tiempo | Últimos 5 minutos (10:34 a 10:39) |
| Servicio mostrado | `products-service` |
| Estado | Healthy, modo Sidecar |

![Grafo de Kiali con tráfico](evidencias/evidencia_kiali.png)

Captura del Traffic Graph completo del namespace `ev3` (agregar aquí cuando esté tomada):

![Traffic Graph namespace ev3](evidencias/kiali-grafo-ev3.png)

---

## 2. Análisis de rutas: quién le habla a quién

| Origen | Destino | Tráfico | Qué significa |
|---|---|---|---|
| `unknown` (el ALB) | `products-service` | 0.4 peticiones por segundo | Son las peticiones que entran desde afuera, por ejemplo cuando consultamos o creamos productos. Kiali las llama "unknown" porque el ALB no tiene sidecar de Istio y no es parte de la malla |
| `orders-service` | `products-service` | 0.15 peticiones por segundo (la etiqueta está cortada en la captura) | Cada vez que se crea una orden, `orders-service` le pregunta a `products-service` si el producto existe y le descuenta el stock |
| Todas las entradas | `products-service` | 0.55 peticiones por segundo | Es la suma de las dos rutas anteriores (0.4 más 0.15) |

Explicado simple: `products-service` recibe peticiones por dos caminos, directo desde afuera y a través de `orders-service`. Eso confirma que la comunicación entre los dos microservicios pasa por la malla y que Kiali la detecta.

La flecha de `orders-service` a `products-service` tiene un candado. Eso quiere decir que esa comunicación va cifrada con mTLS, sin que tuviéramos que programar nada en el código.

---

## 3. Análisis de latencias: cuánto demoran las peticiones

| Ruta | Latencia observada | Qué significa |
|---|---|---|
| Hacia `products-service` (todas las entradas) | 48 ms | Cada petición se responde en menos de medio segundo, con bastante margen. Para una API con base de datos RDS es un tiempo normal |
| `orders-service` hacia `products-service` | (completar con el valor del Traffic Graph completo) | Sirve para ver cuánto aporta la llamada interna al tiempo total de crear una orden |

Con estos valores no vemos ninguna ruta lenta. Si en alguna prueba la latencia subiera mucho, el siguiente paso sería revisar los logs del servicio y el uso de CPU en CloudWatch.

---

## 4. Análisis de errores

| Qué se revisó | Resultado | Explicación |
|---|---|---|
| Color de las flechas en la captura | Todas verdes | Kiali pinta de naranja o rojo las rutas que tienen respuestas con error, así que en ese momento no había errores visibles |
| Estado del servicio | Healthy | Kiali lo considera sano en el rango de tiempo consultado |
| Prueba con producto que no existe (`product_id` 999) | (completar tras la prueba) | `products-service` responde 404 y `orders-service` devuelve ese mismo 404 al cliente |
| Prueba con stock insuficiente (cantidad mayor al stock) | (completar tras la prueba) | `products-service` responde 409 y `orders-service` devuelve 409 al cliente |

Las respuestas con código 4xx y 5xx cuentan como error para Kiali. Por eso las dos pruebas de la tabla sirven para ver cómo aparece un error en el grafo: la flecha entre `orders-service` y `products-service` debería cambiar de color y mostrar un porcentaje de error.

Comandos para generar los errores (reemplazar `<ALB_DNS>`):

```powershell
# Orden con un producto que no existe: debería dar 404.
Invoke-RestMethod -Method Post -Uri http://<ALB_DNS>/orders -ContentType application/json -Body '{"customer_name":"Prueba error","product_id":999,"quantity":1}'

# Orden con una cantidad mayor al stock: debería dar 409.
Invoke-RestMethod -Method Post -Uri http://<ALB_DNS>/orders -ContentType application/json -Body '{"customer_name":"Prueba stock","product_id":1,"quantity":9999}'
```

---

## 5. Conclusión

| Pregunta | Respuesta |
|---|---|
| ¿Por dónde pasa el tráfico? | Desde el ALB hacia `products-service`, y desde `orders-service` hacia `products-service` cuando se crea una orden |
| ¿Qué tan rápido responde? | Unos 48 ms hacia `products-service`, un tiempo bajo y estable |
| ¿Hubo errores? | En la captura no, todas las rutas estaban en verde. Las pruebas de la sección 4 permiten ver cómo se ven los errores en el grafo |
| ¿Está cifrada la comunicación entre servicios? | Sí, Kiali muestra el candado de mTLS en la ruta entre `orders-service` y `products-service` |
| ¿Para qué nos sirvió Kiali? | Para ver de forma gráfica y en tiempo real cómo se comunican los microservicios, sin tener que revisar logs uno por uno |
