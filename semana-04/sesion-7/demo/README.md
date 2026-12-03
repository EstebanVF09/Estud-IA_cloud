# Demo · tres nginx detrás de un balanceador

Un clúster local de minikube, un namespace y tres réplicas de la imagen pública `nginx`. Un Service `LoadBalancer` reparte el tráfico. No hay cuenta de GitHub ni registro de imágenes.

## Prerrequisitos

- Docker
- [minikube](https://minikube.sigs.k8s.io/)
- kubectl

```bash
brew install minikube kubectl
```

## Arranque

Desde esta carpeta:

```bash
./scripts/up.sh
```

El script enciende minikube con el driver de Docker si todavía no está corriendo, aplica `k8s/nginx.yaml` y espera a que las tres réplicas estén listas.

En otra terminal, déjala abierta:

```bash
minikube tunnel
```

Sin ese túnel el Service se queda en `EXTERNAL-IP` `<pending>`. Con el túnel, minikube le asigna una IP en tu máquina.

```bash
kubectl -n demo get svc nginx
curl -s http://<EXTERNAL-IP>/
```

Cada respuesta dice `hola desde` y el nombre de un pod. Repite `curl` varias veces: el balanceador va cambiando de réplica.

`./scripts/status.sh` muestra los pods, el Service y los tres endpoints.

## Si una réplica desaparece

```bash
kubectl -n demo delete pod <nombre-de-un-pod>
curl -s http://<EXTERNAL-IP>/
./scripts/status.sh
```

El Service sigue respondiendo con los pods que quedan. El Deployment vuelve a crear el que faltaba hasta llegar otra vez a tres.

## Parar

```bash
./scripts/down.sh
```

Borra el namespace `demo`. Minikube sigue encendido. `minikube stop` apaga el clúster.

## Qué hay en el manifiesto

| Objeto | Nombre | Para qué |
|---|---|---|
| Namespace | `demo` | Todo el ejemplo vive aquí |
| Deployment | `nginx` | Pide 3 pods de `nginx:1.27-alpine` |
| Service | `nginx` | `LoadBalancer` en el puerto 80, selector `app: nginx` |

Cada contenedor escribe su hostname en la página de inicio antes de arrancar nginx. Así se ve qué réplica contestó. La imagen no se construye en este repo: Kubernetes la descarga de Docker Hub.
