# Taller: VPC conceptos básicos de networking en AMAZON WEB SERVICES

Microtaller de la sesión 6. El entorno levanta un emulador de AWS con una red ya creada. El trabajo es descubrir esa red con AWS CLI y completar el security group del backend.

No hace falta una cuenta de AWS. Hacen falta Docker y [`just`](https://github.com/casey/just).

La arquitectura del entorno está en [docs/architecture.md](docs/architecture.md). Si algo no arranca, [docs/troubleshooting.md](docs/troubleshooting.md).

## Qué hay al empezar


| Recurso | Detalle |
|---|---|
| VPC `workshop-vpc` | `10.0.0.0/16` |
| Subred `public-subnet` | `10.0.1.0/24`, con ruta `0.0.0.0/0` hacia el Internet Gateway |
| Subred `private-subnet` | `10.0.2.0/24`, sin ruta hacia el Internet Gateway |
| Internet Gateway `workshop-igw` | asociado a la VPC |
| Tabla `public-rt` | asociada solo a la subred pública |
| Security group `frontend-sg` | existe para usarlo como origen |
| Security group `backend-sg` | existe, sin la regla de entrada del ejercicio |

La subred privada no tiene tabla propia. Usa la tabla principal de la VPC, que solo tiene la ruta local. En este taller no hay que crear esa tabla ni una ruta por defecto para la subred privada.

## Síntoma

Abre <http://localhost:8080>.

El frontend muestra:

```text
No encontré al BK
```

El proceso del backend sí responde. Compruébalo directo, sin pasar por el frontend:

```bash
just up 
curl -s http://127.0.0.1:8000/health
```

La respuesta es un JSON con `"message": "Hello from BK!"`.

## Arranque

Desde esta carpeta:

```bash
just up
```

El comando construye los contenedores, espera a que el emulador responda y crea la red. La segunda vez que se ejecuta el aprovisionamiento no duplica los recursos, mientras el emulador siga en marcha.


## Descubrir la red

El AWS CLI corre dentro del contenedor `ansible`. No hace falta instalarlo ni configurar credenciales en la máquina.

```bash
just aws sts get-caller-identity
just aws ec2 describe-vpcs --output table
just aws ec2 describe-subnets --output table
just aws ec2 describe-internet-gateways --output table
just aws ec2 describe-route-tables --output table
just aws ec2 describe-security-groups \
  --filters Name=group-name,Values=frontend-sg,backend-sg \
  --output json
```

La cuenta `000000000000` es la del emulador. Si aparece otra cuenta, la petición no está yendo al laboratorio.

`describe-vpcs` muestra dos VPC. Una es la VPC por defecto del emulador, `172.31.0.0/16`, con sus subredes `172.31.0.0/20` y siguientes. La del taller es `workshop-vpc`, `10.0.0.0/16`. Los security groups del ejercicio están en esa segunda VPC: `frontend-sg` y `backend-sg`.

Con esas salidas se puede responder:

1. ¿Cuál es el id de la VPC y cuáles son sus dos CIDR de subred?
2. ¿Qué subred tiene ruta `0.0.0.0/0`, y hacia qué Internet Gateway apunta?
3. ¿Qué rutas tiene la tabla principal, la que no se llama `public-rt`?
4. ¿Qué reglas de entrada tiene `backend-sg`?

## Ejercicio

`backend-sg` no deja entrar tráfico TCP `8000` desde `frontend-sg`.

Esa es la regla que falta. Agrégala, vuelve a describir el grupo y recarga la página.

```bash
FRONTEND_SG=$(just aws ec2 describe-security-groups \
  --filters Name=group-name,Values=frontend-sg \
  --query 'SecurityGroups[0].GroupId' \
  --output text)

BACKEND_SG=$(just aws ec2 describe-security-groups \
  --filters Name=group-name,Values=backend-sg \
  --query 'SecurityGroups[0].GroupId' \
  --output text)

just aws ec2 authorize-security-group-ingress \
  --group-id "$BACKEND_SG" \
  --protocol tcp \
  --port 8000 \
  --source-group "$FRONTEND_SG"

just aws ec2 describe-security-groups \
  --group-ids "$BACKEND_SG" \
  --query 'SecurityGroups[0].IpPermissions'
```

`IpPermissions` debe mostrar TCP `8000` con `frontend-sg` como origen.

## Ver el backend

Recarga <http://localhost:8080>.

Con la regla presente, el estado es `conectado` y el texto es `Hello from BK!`.

El frontend llama a `http://backend:8000` por la red de Docker y, antes de mostrar esa respuesta, consulta `backend-sg` en el emulador. Sin la regla TCP `8000` desde `frontend-sg`, la página sigue en `No encontré al BK`. El emulador no filtra los paquetes entre contenedores: la página usa la regla de la API como condición.

`just reset` borra la regla, porque el emulador la guarda en memoria. La página vuelve al mensaje inicial. Hay que agregar la regla otra vez y recargar. No hace falta otro comando para cambiar la dirección del backend.

## Parar

```bash
just down
```

El emulador guarda la VPC en memoria. Al apagarlo, la red desaparece, incluida la regla que hayas agregado. `just up` la vuelve a crear sin esa regla.

```bash
just reset
```

borra los contenedores y levanta el entorno desde cero.
