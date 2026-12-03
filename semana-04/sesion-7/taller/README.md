# Taller: el primer Deployment

Cada estudiante abre un clúster ya creado y deja corriendo nginx con `kubectl`. No hay que instalar Kubernetes ni construir una imagen.

El entorno es el [Kubernetes Cluster Playground](https://labs.iximiuz.com/playgrounds/k8s-omni). Son máquinas virtuales: una de trabajo (`dev-machine`), un plano de control y dos workers. Los comandos de esta guía se escriben en la terminal de `dev-machine`. Ahí ya está `kubectl`.

Al arrancar el playground, elige un runtime (containerd sirve) y una red (Flannel sirve). Si lo arrancas sin plugin de red, los pods se quedan en `Pending`.

Todo el trabajo de este taller vive en el namespace `taller`. El Deployment, sus pods y el Service se crean ahí. Sin `-n taller`, `kubectl` los pondría en `default`.

## 1. Comprobar el clúster

```bash
kubectl version --client
kubectl cluster-info
kubectl get nodes
kubectl get pods -A
kubectl get namespaces
```

`kubectl get nodes` tiene que mostrar el plano de control y los dos workers en `Ready`. `kubectl get pods -A` muestra lo que ya existe en `kube-system`. El namespace `taller` todavía no está.

## 2. Crear el namespace

```bash
kubectl create namespace taller
kubectl get namespaces
kubectl get all -n taller
```

`taller` tiene que aparecer en la lista de namespaces. `kubectl get all -n taller` está vacío: todavía no hay Deployment ni Service.

## 3. Crear el Deployment

```bash
kubectl create deployment nginx --image=nginx:1.27-alpine --replicas=3 -n taller
```

Ese comando crea un Deployment llamado `nginx` dentro de `taller`. Kubernetes descarga `nginx:1.27-alpine` y mantiene tres pods en ese mismo namespace. Si un pod termina, el Deployment crea otro hasta volver a tres.

Para ver el YAML que corresponde a ese comando, sin aplicarlo:

```bash
kubectl create deployment nginx --image=nginx:1.27-alpine --replicas=3 --namespace=taller --dry-run=client -o yaml
```

En `metadata.namespace` tiene que decir `taller`.

## 4. Ver el Deployment y los pods

```bash
kubectl get deployment nginx -n taller
kubectl rollout status deployment/nginx -n taller
kubectl get pods -l app=nginx -o wide -n taller
kubectl describe deployment nginx -n taller
```

`READY` en el Deployment debe llegar a `3/3`. En la lista de pods, la columna `NODE` dice en qué worker quedó cada réplica. Esos pods están en `taller`, no en `default`.

Elige un nombre de la lista y míralo de cerca. Sustituye el nombre:

```bash
kubectl get pod -n taller
kubectl describe pod <nombre-del-pod> -n taller
kubectl logs <nombre-del-pod> -n taller
```

`describe` muestra la imagen, el nodo, el namespace y los eventos. Si el pod no arranca, el evento de abajo dice por qué. `logs` enseña lo que escribió nginx.

## 5. Llegar a nginx

El Deployment no publica el puerto por sí solo. Este comando crea un Service en el mismo namespace y lo apunta a los pods con la etiqueta `app=nginx`:

```bash
kubectl expose deployment nginx --port=80 --target-port=80 --name=nginx -n taller
kubectl get service nginx -n taller
kubectl get endpoints nginx -n taller
kubectl get all -n taller
```

`CLUSTER-IP` es una dirección de dentro del clúster. `ENDPOINTS` lista las IP de los pods que están listos. Tienen que aparecer tres. `kubectl get all -n taller` muestra el Deployment, los tres pods y el Service juntos.

Desde la misma terminal de `dev-machine`, abre el Service en el puerto local `8080` y pide la página:

```bash
kubectl port-forward service/nginx 8080:80 -n taller
```

Esa terminal queda ocupada. Abre otra terminal del playground y ejecuta:

```bash
curl -s http://127.0.0.1:8080
```

La respuesta es el HTML de bienvenida de nginx. Para soltar el reenvío, vuelve a la primera terminal y usa `Ctrl+C`.

También se puede pedir la página desde dentro de un pod. La imagen trae `wget`:

```bash
POD=$(kubectl get pod -l app=nginx -n taller -o jsonpath='{.items[0].metadata.name}')
kubectl exec -n taller "$POD" -- wget -qO- http://127.0.0.1
```

## 6. Cambiar el número de réplicas

```bash
kubectl scale deployment/nginx --replicas=4 -n taller
kubectl get pods -l app=nginx -n taller
kubectl scale deployment/nginx --replicas=3 -n taller
kubectl rollout status deployment/nginx -n taller
kubectl get pods -l app=nginx -n taller
```

Al subir, aparece un pod nuevo en `taller`. Al bajar, el Deployment elimina uno hasta dejar tres.

## 7. Borrar un pod y ver que vuelve

```bash
POD=$(kubectl get pod -l app=nginx -n taller -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$POD" -n taller
kubectl get pods -l app=nginx -n taller -w
```

El pod borrado desaparece y entra otro con otro nombre, siempre en `taller`. `Ctrl+C` sale de `-w`. El Deployment sigue pidiendo tres réplicas. El Service actualiza sus endpoints con el pod nuevo.

## 8. Borrar lo creado

```bash
kubectl delete service nginx -n taller
kubectl delete deployment nginx -n taller
kubectl get all -n taller
```

Al borrar el Deployment se borran sus pods. El Service no se borra solo: por eso el primer comando lo elimina aparte. El namespace sigue existiendo, vacío.

Para llevarse el namespace y cualquier cosa que haya quedado dentro:

```bash
kubectl delete namespace taller
kubectl get namespaces
```
