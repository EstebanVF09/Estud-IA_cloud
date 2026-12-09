# Sesión 8 · K8S
# Laboratorio · Métricas de servicios en Kubernetes con Prometheus y Grafana

**Nivel:** Arquitectura en la nube · Capa 2 · Nivel intermedio · Sesión 8 (telemetría)
**Duración estimada:** 60 minutos completos. En clase, el minitaller de 15 minutos usa las secciones 6 a 9 con el stack ya instalado por el profesor.
**Entorno:** un cluster de Kubernetes en el playground [labs.iximiuz.com (k8s-omni)](https://labs.iximiuz.com/playgrounds/k8s-omni) o un cluster local con Minikube.

---

## 1. Qué van a construir

Dos servicios corriendo en Kubernetes, **nginx** (servidor web) y **Redis** (almacén de datos en memoria), con sus métricas expuestas para que Prometheus las recolecte, y un tablero en Grafana que las muestra.

```
  namespace: web                                   namespace: monitoring
  +----------------------------+                 +-----------------------+
  | Pod nginx                  |                 |                       |
  |  - nginx          :80      |                 |  Prometheus           |      +-----------+
  |  - exporter       :9113    | <---- pull ---- |  raspa /metrics       | <--- |  Grafana  |
  +----------------------------+                 |  cada 30 segundos     | HTTP |  paneles  |
  +----------------------------+                 |                       |      +-----------+
  | Pod redis                  |                 |                       |
  |  - redis          :6379    |                 |                       |
  |  - redis_exporter :9121    | <---- pull ---- |                       |
  +----------------------------+                 +-----------------------+
```

Ni nginx ni Redis exponen métricas en formato Prometheus por sí mismos. Por eso cada uno lleva un **sidecar**: un segundo contenedor en el mismo pod que traduce sus estadísticas a formato Prometheus.

---

## 2. Objetivos de aprendizaje

Al terminar, cada integrante debe poder:

- Desplegar aplicaciones con Deployments, exponerlas con Services y aplicar manifiestos YAML.
- Explicar qué es un sidecar y por qué se usa para exportar métricas.
- Instalar Prometheus y Grafana con Helm, y leer los valores (`values`) que cambian su configuración.
- Explicar el modelo pull de Prometheus: quién busca a quién y con qué frecuencia.
- Configurar Grafana para usar Prometheus como fuente de datos (datasource).
- Ejecutar consultas PromQL sobre métricas de dos servicios distintos y comparar qué mide cada uno.
- Importar un tablero (dashboard) en Grafana y relacionar sus paneles con las consultas.

---

## 3. Estructura del proyecto

```
.
├── README.md
├── k8s/
│   ├── 00-namespace.yaml          # namespaces web y monitoring
│   ├── nginx-configmap.yaml       # configuración de nginx con stub_status
│   ├── nginx-deployment.yaml      # nginx + exportador (2 réplicas)
│   ├── nginx-service.yaml         # Service de nginx (HTTP y métricas)
│   ├── redis-deployment.yaml      # redis + redis_exporter (1 réplica)
│   └── redis-service.yaml         # Service de redis (Redis y métricas)
└── helm/
    ├── prometheus-values.yaml     # valores del chart de Prometheus
    └── grafana-values.yaml        # valores del chart de Grafana (datasource incluido)
```

Los archivos de `helm/` se crean en la sección 7 y la sección 8.

---

## 4. Requisitos

| Herramienta | Versión sugerida | Para qué |
|---|---|---|
| kubectl | 1.28 o superior | Interactuar con el cluster. |
| Helm | 3.x | Instalar Prometheus y Grafana. |
| Minikube (si se usa local) | Reciente | Cluster local. |
| Docker (si se usa Minikube) | Reciente | Driver de Minikube. |
| Navegador web | Cualquiera | Abrir Grafana y Prometheus. |

**Verificar antes de empezar:**

```bash
kubectl version --client
helm version
```

Ambos comandos deben responder sin error. Si Helm responde con la versión 2.x, avisar al profesor: este laboratorio usa Helm 3.

---

## 5. Preparar el cluster

### Opción A · Playground labs.iximiuz.com (k8s-omni)

1. Abrir el playground desde el enlace del laboratorio y esperar a que el cluster esté listo.
2. Verificar que el cluster responde:

   ```bash
   kubectl get nodes
   ```

3. Si el playground no trae Helm, instalarlo siguiendo la guía oficial de Helm para el sistema del playground.

> **Nota del profesor:** verificar antes de la clase que el playground permite `kubectl port-forward` y que tiene al menos 2 CPU y 4 GB de memoria disponibles para Prometheus y Grafana.

### Opción B · Minikube

```bash
minikube start --cpus 4 --memory 6144
minikube addons enable metrics-server
kubectl get nodes
```

El addon `metrics-server` no es obligatorio, pero permite comparar los datos de Prometheus con `kubectl top`.

---

## 6. Desplegar nginx y Redis

Los manifiestos están en la carpeta `k8s/`. Cada archivo tiene un propósito concreto:

- **nginx-configmap.yaml** activa el módulo `stub_status` de nginx, que publica estadísticas de conexiones y peticiones. El exportador las lee desde esa página.
- **nginx-deployment.yaml** define dos réplicas de nginx. Cada pod tiene dos contenedores: nginx y su exportador (puerto 9113).
- **redis-deployment.yaml** define una réplica de Redis con su exportador `redis_exporter` (puerto 9121). Redis corre sin persistencia (`--appendonly no`), adecuado para el laboratorio.
- Ambos Deployments llevan las anotaciones `prometheus.io/scrape`, `prometheus.io/port` y `prometheus.io/path`. Esas anotaciones son las que Prometheus usa para descubrir los pods a recolectar.

### 6.1 Crear namespaces y aplicar los manifiestos

Desde la raíz del proyecto:

```bash
kubectl apply -f k8s/00-namespace.yaml
kubectl apply -f k8s/nginx-configmap.yaml
kubectl apply -f k8s/nginx-deployment.yaml
kubectl apply -f k8s/nginx-service.yaml
kubectl apply -f k8s/redis-deployment.yaml
kubectl apply -f k8s/redis-service.yaml

kubectl rollout status deployment/nginx -n web
kubectl rollout status deployment/redis -n web
```

### 6.2 Verificar

```bash
kubectl get pods -n web
```

Cada pod debe mostrar `2/2` en READY (nginx + exporter, redis + exporter).

Verificar que cada exportador entrega métricas:

```bash
# nginx
kubectl port-forward -n web deploy/nginx 9113:9113 &
curl -s http://localhost:9113/metrics | grep nginx_connections_active
kill %1

# redis
kubectl port-forward -n web deploy/redis 9121:9121 &
curl -s http://localhost:9121/metrics | grep redis_up
kill %1
```

Cada comando debe mostrar al menos una línea. La línea de Redis debe ser `redis_up 1`.

---

## 7. Instalar Prometheus con Helm

### 7.1 Agregar el repositorio

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
```

### 7.2 Archivo de valores

Crear `helm/prometheus-values.yaml`:

```yaml
# Desactivamos componentes que no necesitamos en el laboratorio
alertmanager:
  enabled: false

prometheus-pushgateway:
  enabled: false

# Para el laboratorio, los datos se guardan en el pod.
# No es adecuado para producción: al reiniciar el pod se pierden las métricas.
server:
  persistentVolume:
    enabled: false
  retention: "2d"

# kube-state-metrics expone el estado de los objetos de Kubernetes
kube-state-metrics:
  enabled: true

# node-exporter expone métricas de los nodos
prometheus-node-exporter:
  enabled: true
```

### 7.3 Instalar

```bash
helm install prometheus prometheus-community/prometheus \
  --namespace monitoring \
  -f helm/prometheus-values.yaml
```

**Verificar:**

```bash
helm list -n monitoring
kubectl get pods -n monitoring
```

El pod `prometheus-server-...` debe estar en `Running`.

---

## 8. Instalar Grafana con Helm

Grafana se instala por separado para que los alumnos vean la conexión entre ambas herramientas.

### 8.1 Agregar el repositorio

```bash
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update
```

### 8.2 Archivo de valores

Crear `helm/grafana-values.yaml`:

```yaml
adminUser: admin
adminPassword: admin-lab-2026   # Cambiar en cualquier entorno compartido

service:
  type: ClusterIP
  port: 80

persistence:
  enabled: false   # Laboratorio: los tableros se pierden al reiniciar el pod

# Fuente de datos configurada automáticamente
datasources:
  datasources.yaml:
    apiVersion: 1
    datasources:
      - name: Prometheus
        type: prometheus
        access: proxy
        url: http://prometheus-server.monitoring.svc.cluster.local:80
        isDefault: true
        jsonData:
          timeInterval: 30s
```

La sección `datasources` le indica a Grafana dónde está Prometheus. El nombre `prometheus-server` lo genera el chart a partir del nombre de release (`prometheus`).

### 8.3 Instalar

```bash
helm install grafana grafana/grafana \
  --namespace monitoring \
  -f helm/grafana-values.yaml
```

**Verificar:**

```bash
kubectl get pods -n monitoring
kubectl get svc -n monitoring
```

Deben existir los servicios `prometheus-server` y `grafana`, y el pod de Grafana debe estar en `Running`.

---

## 9. Verificar la recolección en Prometheus

Este laboratorio usa **recolección por anotaciones**: el chart de Prometheus recolecta cualquier pod con `prometheus.io/scrape: "true"`.

```bash
kubectl port-forward -n monitoring svc/prometheus-server 9090:80
```

Abrir `http://localhost:9090` y entrar a **Status → Targets**. En el grupo `kubernetes-pods` deben aparecer:

- Dos pods de nginx con estado `UP`.
- Un pod de redis con estado `UP`.

Si alguno aparece `DOWN`, ir a la sección 15.

> **Alternativa avanzada (no requerida):** con el *Prometheus Operator* (incluido en el chart *kube-prometheus-stack*) se usa un recurso ServiceMonitor en lugar de anotaciones. El concepto es el mismo; cambia cómo se declara el objetivo.

---

## 10. Conectar Grafana con Prometheus

El datasource quedó configurado en la sección 8. Para verificarlo:

1. Abrir Grafana:

   ```bash
   kubectl port-forward -n monitoring svc/grafana 3000:80
   ```

2. Entrar a `http://localhost:3000` con usuario `admin` y la contraseña de `grafana-values.yaml`. Si se cambió, obtenerla con:

   ```bash
   kubectl get secret -n monitoring grafana -o jsonpath='{.data.admin-password}' | base64 -d; echo
   ```

3. Ir a **Connections → Data sources**, abrir **Prometheus** y pulsar **Save & test**. Debe aparecer *Successfully queried the Prometheus API*.

Si aparece error de conexión, revisar que la URL sea `http://prometheus-server.monitoring.svc.cluster.local:80` y que el pod de Prometheus esté en `Running`.

---

## 11. Consultar las métricas de nginx y de Redis

Con el port-forward de Prometheus abierto (`http://localhost:9090`), ir a la pestaña **Graph**.

### 11.1 nginx

| Consulta | Qué muestra |
|---|---|
| `nginx_connections_active` | Conexiones activas en cada pod de nginx. |
| `rate(nginx_http_requests_total[5m])` | Peticiones por segundo en los últimos 5 minutos. |
| `sum(rate(nginx_http_requests_total[5m]))` | Peticiones por segundo del servicio completo. |

Generar tráfico hacia nginx:

```bash
kubectl run carga-nginx --rm -it --image=busybox:1.36 -n web --restart=Never -- \
  sh -c 'while true; do wget -q -O- http://nginx.web.svc.cluster.local >/dev/null; done'
```

Dejar correr un minuto y volver a consultar `rate(nginx_http_requests_total[5m])`. Detener la carga con `Ctrl+C`.

### 11.2 Redis

| Consulta | Qué muestra |
|---|---|
| `redis_up` | 1 si el exportador puede hablar con Redis, 0 si no. |
| `redis_connected_clients` | Clientes conectados a Redis. |
| `redis_memory_used_bytes` | Memoria que usa Redis. |
| `rate(redis_commands_processed_total[5m])` | Comandos por segundo procesados por Redis. |
| `rate(redis_keyspace_hits_total[5m]) / (rate(redis_keyspace_hits_total[5m]) + rate(redis_keyspace_misses_total[5m]))` | Proporción de lecturas que encuentran su clave (aciertos). |

Generar operaciones contra Redis:

```bash
kubectl run carga-redis --rm -it --image=redis:7.4-alpine -n web --restart=Never -- \
  sh -c 'while true; do redis-cli -h redis SET clave-$(date +%s) valor >/dev/null; redis-cli -h redis GET clave-1 >/dev/null; done'
```

Observar cómo sube `rate(redis_commands_processed_total[5m])`. Detener con `Ctrl+C`.

### 11.3 Comparar los dos servicios

Escribir en una sola consulta el número de réplicas de nginx y de Redis que reportan métricas:

```
count by (job) (up{job="kubernetes-pods"})
```

**Pregunta para pensar:** ¿qué mide `nginx_connections_active` que `redis_connected_clients` no mide, y viceversa? ¿Por qué un mismo método (RED o USE) sirve para los dos servicios?

**Relación con la sesión:** la ventana `[5m]` es el período sobre el que se calcula la tasa. Una ventana corta reacciona más rápido pero genera más ruido.

---

## 12. Importar un tablero en Grafana

El profesor proporcionará la plantilla (dashboard) que se usará.

1. En Grafana, ir a **Dashboards → New → Import**.
2. Elegir una opción:
   - **Por ID:** escribir el identificador de la plantilla de [grafana.com/grafana/dashboards](https://grafana.com/grafana/dashboards/) y pulsar **Load**.
   - **Por archivo:** cargar el archivo JSON de la plantilla.
3. En el campo **Prometheus** (datasource), seleccionar **Prometheus**.
4. Pulsar **Import**.

**Revisar el tablero:**

- Algunos paneles mostrarán *No data* si la plantilla espera métricas que este laboratorio no expone. Identificar qué métrica falta y por qué es parte del aprendizaje.
- Abrir **Edit** en un panel y comparar su consulta PromQL con las de la sección 11.

> **Nota del profesor:** verificar que la plantilla use métricas `nginx_*`, `redis_*` o de Kubernetes que sí existan en este laboratorio.

---

## 13. Verificación final

Marcar cada punto antes de entregar la evidencia:

- [ ] `kubectl get pods -n web` muestra los pods de nginx y de redis con `2/2`.
- [ ] `kubectl get pods -n monitoring` muestra Prometheus y Grafana en `Running`.
- [ ] En Prometheus, **Status → Targets** muestra los pods de nginx y de redis como `UP`.
- [ ] En Grafana, el datasource **Prometheus** responde a *Save & test*.
- [ ] `nginx_connections_active` devuelve datos en Prometheus.
- [ ] `redis_up` devuelve 1 en Prometheus.
- [ ] El tablero importado muestra al menos un panel con datos.

---

## 14. Evidencias a entregar

Cada equipo entrega una carpeta `evidencias/` con:

1. Salida de `kubectl get pods -n web -o wide` y `kubectl get pods -n monitoring`.
2. Captura o salida de Prometheus en **Status → Targets** con los pods de nginx y redis en `UP`.
3. Captura del resultado de *Save & test* en el datasource de Grafana.
4. Captura de un panel con datos del tablero importado.
5. Captura de una consulta de nginx y una de redis, con su resultado.
6. Respuesta escrita a estas preguntas:
   - ¿Qué métrica de nginx y cuál de Redis usarías para saber si los usuarios reciben un servicio degradado? ¿Por qué esas?
   - ¿Qué pasaría con las métricas si el pod de Prometheus o el de Redis se reinician en este laboratorio? ¿Qué cambiarías para producción?
   - ¿Qué no puede afirmar tu tablero sobre la experiencia real de un usuario?

---

## 15. Solución de problemas

| Síntoma | Causa probable | Qué revisar |
|---|---|---|
| El pod de nginx muestra `1/2` | El exportador no puede leer `stub_status`. | `kubectl logs -n web deploy/nginx -c exporter`. Revisar que `--nginx.scrape-uri` apunte a `127.0.0.1:80/stub_status`. |
| El pod de redis muestra `1/2` | El exportador no conecta con Redis. | `kubectl logs -n web deploy/redis -c exporter`. Revisar que `REDIS_ADDR` sea `redis://127.0.0.1:6379`. |
| `redis_up` devuelve 0 | Redis no responde al exportador. | `kubectl exec -n web deploy/redis -c redis -- redis-cli ping` debe responder `PONG`. |
| `curl` a `/stub_status` responde 403 | El bloque `allow 127.0.0.1` no coincide con la conexión. | Ejecutar la prueba desde dentro del contenedor nginx, no desde fuera del pod. |
| Prometheus no muestra los pods en Targets | Las anotaciones no están en la plantilla del pod. | `kubectl get pods -n web -o yaml \| grep prometheus.io`. Las anotaciones deben estar en `spec.template.metadata`, no en el Deployment. |
| Grafana dice *Bad Gateway* o no conecta con Prometheus | La URL del datasource es incorrecta. | Revisar `kubectl get svc -n monitoring`. El servicio debe llamarse `prometheus-server`. |
| El pod de Prometheus queda en `Pending` | No hay memoria o CPU suficiente en el nodo. | `kubectl describe pod -n monitoring -l app.kubernetes.io/name=prometheus`. Buscar el evento `FailedScheduling`. |
| El tablero muestra *No data* | El rango de tiempo es muy corto o el datasource no está seleccionado. | Cambiar el rango a *Last 1 hour* y revisar que el datasource del panel sea **Prometheus**. |
| Los datos de Redis desaparecen tras reiniciar | Redis corre sin persistencia en el laboratorio. | Es el comportamiento esperado. Documentarlo en la evidencia como limitación. |
| `helm install` falla porque el release ya existe | Ya se instaló antes en el mismo namespace. | `helm list -n monitoring`. Usar `helm upgrade` o desinstalar con `helm uninstall`. |

---

## 16. Limpieza

```bash
helm uninstall grafana -n monitoring
helm uninstall prometheus -n monitoring
kubectl delete namespace web monitoring
```

En Minikube, opcionalmente:

```bash
minikube delete
```

---

## 17. Notas para el profesor

- **Antes de la clase:** instalar el stack completo en el cluster del profesor y dejar elegida la plantilla de Grafana. Así el minitaller de 15 minutos se concentra en la conexión y la verificación.
- **Verificar versiones:** etiquetas de imágenes (`nginx/nginx-prometheus-exporter:1.3.0`, `oliver006/redis_exporter:v1.62.0`, `redis:7.4-alpine`), versión del chart de Prometheus y de Grafana. Los nombres de métricas de los exportadores dependen de su versión; si cambian, ajustar las consultas de la sección 11.
- **Redis sin persistencia:** es intencional para el laboratorio. Aprovecharlo para discutir por qué una base de datos en producción necesita un StatefulSet con volumen persistente.
- **Contraseñas:** la contraseña de Grafana en `grafana-values.yaml` es solo para el laboratorio. No reutilizarla en ningún entorno compartido.
- **Sin Helm en el playground:** si no se puede instalar Helm, usar `helm template` para generar los manifiestos y aplicarlos con `kubectl apply`. Registrar esa condición en la evidencia.
- **Fuente vigente:** la documentación oficial de Helm, Prometheus, Grafana y de cada exportador es la referencia. Este README no sustituye sus APIs ni sus valores por defecto.