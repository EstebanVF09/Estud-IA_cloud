# Sesión 7 · Kubernetes para operación

Qué cambia cuando una aplicación tiene muchas réplicas y varios nodos: objetos, sondas y una reversión dentro del clúster.

El taller de los alumnos está en [taller](taller/README.md): un Deployment de nginx en el namespace `taller`, dentro del [playground de iximiuz](https://labs.iximiuz.com/playgrounds/k8s-omni).

En la planeación de la semana 4 esta clase es la Sesión 1. En el repositorio es `sesion-7`.

| Bloque | Min | Contenido |
|---|---|---|
| Apertura | 5 | Qué cambia cuando una aplicación tiene muchas réplicas y varios nodos |
| Clase 1: arquitectura | 15 | Plano de control y nodos, y qué administra EKS frente a lo que administra el equipo |
| Clase 2: objetos básicos | 20 | Pods, Deployments, Services e Ingress; cómo un Service encuentra sus pods |
| Clase 3: sondas | 15 | Readiness frente a liveness, y cómo una sonda mal diseñada puede reiniciar un servicio sano o mantener uno roto en el balanceador |
| Microtaller | 30 | Un Deployment con dos réplicas y un Service en un clúster local, con una versión defectuosa y `rollout undo` |
| Receso | 15 | Descanso |
| Demostración | 20 | Diagnóstico de un pod en `CrashLoopBackOff` y otro en `Pending`, con `describe`, `logs` y eventos |
| EKS en AWS | 15 | Cómo se cobra el plano de control, los nodos y Fargate; qué se administra en cada caso |
| Estrategias en Kubernetes | 15 | `maxSurge` y `maxUnavailable`; por qué el canary requiere una herramienta adicional |
| Mentoría | 20 | Atención individual al proyecto de cada alumno |
| Síntesis | 5 | Qué decide la sonda y qué decide el despliegue |

Si AWS Emulator no implementa EKS, el clúster local (kind o minikube) es un equivalente y hay que declararlo como tal. La diferencia está en el plano de control gestionado, no en los objetos.

La evidencia de la semana está en el [README de la semana](../README.md). Las presentaciones, cuando existan, van en [recursos](../recursos/README.md).

## Laboratorio

Demostración local: tres pods del backend, un Service que solo envía tráfico a los que pasan readiness, y un frontend que cuenta las versiones. El clúster es kind. No es EKS: el plano de control corre en tu máquina. Los objetos (Deployment, Service, sondas) son los mismos.

Reemplaza `TU_USUARIO_GITHUB` por tu usuario de GitHub, en minúsculas, antes de publicar o de cambiar el nombre de la imagen. En este repositorio el owner es `RafaelCampoTech`, así que en GHCR el dueño queda `rafaelcampotech`. Hay que cambiarlo en los manifiestos de `k8s/`, en `scripts/common.sh` y en los workflows. Los paquetes de GHCR tienen que quedar **públicos** para que un clúster los descargue sin credenciales. En local no hace falta: `scripts/up.sh` construye la imagen y la carga en kind.

GitHub Actions solo ejecuta workflows de la raíz del repositorio. Los que corren están en `.github/workflows/build-backend.yml` y `.github/workflows/build-frontend.yml`. La copia dentro de `semana-04/sesion-7/.github/workflows/` usa rutas relativas por si esta carpeta se separa del resto del repo.

`/admin/fail` y `/admin/recover` son de la clase. No son endpoints de producción. El backend también responde `Access-Control-Allow-Origin: *` para que el navegador pueda leer el JSON. Tampoco es una configuración de producción.

### Prerrequisitos

- Docker
- [kind](https://kind.sigs.k8s.io/)
- kubectl
- [cloud-provider-kind](https://github.com/kubernetes-sigs/cloud-provider-kind), en una terminal aparte
- Node.js 20, solo para correr `npm test` fuera de la imagen

```bash
brew install kind kubectl cloud-provider-kind
node --version
```

En otra terminal, y déjala abierta durante la clase:

```bash
sudo cloud-provider-kind
```

Sin ese proceso el Service se queda en `EXTERNAL-IP` `<pending>`.

Alternativa: MetalLB dentro del clúster, con un rango de IP de la red Docker `kind`. No está instalada por estos scripts. cloud-provider-kind es el camino de la clase.

### Demostración

Desde `semana-04/sesion-7`:

1. `./scripts/up.sh` crea el clúster `bk-demo` (un control plane y dos workers), construye `ghcr.io/TU_USUARIO_GITHUB/bk-demo:v1` con `APP_VERSION=1.0.0`, la carga en kind y aplica el namespace, el Deployment v1 con 3 réplicas, el PDB y el Service.
2. Copia la línea `BACKEND_URL=http://<ip>` que imprime el script a `.env`. Luego `docker compose up -d` y abre <http://localhost:8081>. Pulsa **Consultar backend** varias veces. El JSON es `{ "mensaje": "hola", "version": "1.0.0" }` y el contador suma esa versión. La hora de cada consulta aparece debajo del botón.
3. `./scripts/break-one-pod.sh` elige un pod Ready y llama a `POST /admin/fail` dentro del contenedor. `./scripts/status.sh` lo muestra con `READY` en `false`. El Service lo saca de los endpoints. Las consultas siguientes siguen respondiendo `1.0.0` desde los otros dos pods.
4. `./scripts/recover.sh` llama a `POST /admin/recover` en ese pod. Al volver el readiness, entra otra vez al balanceo.
5. `./scripts/upgrade-v2.sh` construye la imagen `:v2` con `APP_VERSION=2.0.0`, aplica `k8s/backend-deployment-v2.yaml` y espera su rollout. Mientras v1 y v2 tienen réplicas, el contador muestra `1.0.0` y `2.0.0`. Enter deja `bk-v1` en 0 réplicas. Al terminar, las consultas quedan en `2.0.0`.

`replicas: 3` es cuántos pods quiere el Deployment. El PDB `minAvailable: 2` no crea pods: impide un desalojo voluntario que deje menos de dos pods con `app: bk-demo`. La diferencia está explicada en [k8s/README.md](k8s/README.md).

La liveness también llama a `/healthz`, pero tolera más fallos que la readiness. Durante la demo el pod marcado sigue corriendo y sale del balanceo. Si permanece fallido varios minutos, kubelet reinicia el contenedor y el fallo en memoria desaparece.

### Comandos para comprobar cada paso

```bash
cd semana-04/sesion-7
npm --prefix backend test
./scripts/up.sh
curl -s "$(kubectl --context kind-bk-demo -n bk-demo get svc bk-demo -o jsonpath='http://{.status.loadBalancer.ingress[0].ip}')/"
cp .env.example .env
# edita BACKEND_URL con la IP que imprimió up.sh
docker compose up -d
# abre http://localhost:8081 y pulsa Consultar backend
./scripts/status.sh
./scripts/break-one-pod.sh
./scripts/status.sh
./scripts/recover.sh
./scripts/status.sh
./scripts/upgrade-v2.sh
./scripts/down.sh
```

Si el navegador no llega a la IP del LoadBalancer, la comprobación desde el host es el `curl` de arriba. El contenedor del frontend está en la red Docker `kind`, que es la red donde kind publica esa IP. Si `curl` desde el host no responde, cloud-provider-kind no está enrutando. Puedes seguir la demo del readiness con el Service, sin la IP externa:

```bash
kubectl --context kind-bk-demo -n bk-demo port-forward svc/bk-demo 18080:80
```

y en `.env` usar `BACKEND_URL=http://127.0.0.1:18080`. Eso sigue pasando por el Service: un pod con readiness en falso no recibe esas peticiones. No demuestra la IP del LoadBalancer.

### Imágenes en GHCR

Un push a `main` que toque `backend/` o `frontend/` publica en GHCR. Un tag Git `v1.0.0` etiqueta la imagen como `v1` y como el SHA corto, con `APP_VERSION=1.0.0`. Un tag `v2.0.0` etiqueta `v2` y el SHA, con `APP_VERSION=2.0.0`. El frontend usa el mismo esquema de tags y no recibe `APP_VERSION`.

Después del primer push, en el paquete de GHCR cambia la visibilidad a pública. Si se queda privado, kind intenta descargarlo y el pod queda en `ImagePullBackOff` cuando la imagen no se cargó con `kind load`.
