# Taller 3 · Argo CD en kind

Instalas Argo CD, aplicas una Application ya escrita y cambias el tag de la imagen con un commit. El clúster se sincroniza solo. Después borras el Deployment desde Argo CD y compruebas que el clúster lo pierde.

Duración: 35 minutos. Entregas una captura del estado antes del cambio y otra después, más las dos respuestas del cierre.

Hacen falta Docker, kind, kubectl y la CLI `argocd`. La imagen de partida es `nginx:1.27-alpine`. La imagen siguiente es `nginx:1.26-alpine`. Las dos ya están publicadas: en este taller nadie construye una imagen.

## 1. Instalar (5 min)

```bash
chmod +x install-cli.sh install.sh
./install-cli.sh
./install.sh
kubectl get pods -n argocd
```

`install-cli.sh` detecta macOS o Windows e instala la CLI `argocd`. En Windows se corre desde Git Bash. Los pods de `argocd` quedan en `Running`. El script imprime la contraseña inicial en verde. Esa contraseña se usa para entrar y no se guarda en el repositorio.

Para la interfaz:

```bash
kubectl -n argocd port-forward svc/argocd-server 8080:443
```

El usuario es `admin`.

## 2. Aplicar la Application (10 min)

Crea un fork de este repositorio y sustituye `TU_USUARIO` en `application.yaml` por tu usuario de GitHub. Argo CD lee esa URL.

```bash
kubectl apply -f application.yaml
argocd login localhost:8080 --username admin --password '<la-contraseña>' --insecure
argocd app get taller-app
```

Anota el sync y el health de ese momento.

## 3. Cambiar la imagen (10 min)

En `config/deployment.yaml`, la línea `image:` pasa de `nginx:1.26-alpine` a `nginx:1.27-alpine`.

```bash
git add config/deployment.yaml
git commit -m "Cambia la imagen de la aplicación a v2"
git push
argocd app get taller-app
kubectl get pods -n taller -o jsonpath='{.items[0].spec.containers[0].image}{"\n"}'
```

El commit que muestra `argocd app get` es el que acabas de subir. La imagen del pod es `nginx:1.26-alpine`.

`selfHeal` y `git revert` los muestra el docente.

## 4. Borrar el Deployment desde Argo CD (5 min)

El Deployment `app` del namespace `taller` lo creó Argo CD al sincronizar el manifiesto. Bórralo desde Argo CD. El clúster pierde ese Deployment y sus pods: la Application y los objetos del clúster están conectados.

```bash
argocd app delete-resource taller-app \
  --group apps \
  --kind Deployment \
  --resource-name app \
  --namespace taller
kubectl get deploy,pods -n taller
kubectl get service -n taller
```

`kubectl get deploy,pods` ya no muestra el Deployment `app` ni sus pods. El Service `app` permanece en `taller`. El archivo `config/deployment.yaml` sigue en Git. Sin un sync nuevo, el Deployment sigue ausente.

## 5. Cierre (5 min)

Responde por escrito:

1. Qué evidencia confirma que el sync ocurrió.
2. Qué quedó sin comprobar.

## Cierre oral

Explica qué ocurre entre el commit y el pod nuevo, y en qué momento Argo CD marca la aplicación como `OutOfSync`.

Cuando las respuestas estén listas, limpia el sistema con `clean.sh`. El script borra Argo CD y destruye el clúster `taller-gitops`.

```bash
chmod +x clean.sh
./clean.sh
```
