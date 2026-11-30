# Taller: una VPC que ya existe

Microtaller de la sesión 6. El entorno levanta un emulador de AWS con una red ya creada. El trabajo es descubrir esa red con AWS CLI y completar el security group del backend.

No hace falta una cuenta de AWS. Hacen falta Docker y [`just`](https://github.com/casey/just).

La arquitectura del entorno está en [docs/architecture.md](docs/architecture.md). Si algo no arranca, [docs/troubleshooting.md](docs/troubleshooting.md).

## Qué hay al empezar

`just up` deja esta red en el emulador:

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
curl -s http://127.0.0.1:8000/health
```

La respuesta es un JSON con `"message": "Hello from BK!"`.

## Arranque

Desde esta carpeta:

```bash
just up
```

El comando construye los contenedores, espera a que el emulador responda y crea la red. La segunda vez que se ejecuta el aprovisionamiento no duplica los recursos, mientras el emulador siga en marcha.

Para ver el resto de comandos: `just`.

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

Esa es la regla que falta. Agrégala y vuelve a describir el grupo. La evidencia del ejercicio es la regla nueva en la API, no un cambio en la página.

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

## La página no cambia

Vuelve a <http://localhost:8080> y pulsa Reintentar. El texto sigue siendo `No encontré al BK`.

El security group vive en la API del emulador. El frontend y el backend son contenedores de Docker. El emulador no mete esos contenedores en las subredes y no filtra su tráfico con security groups ni con tablas de rutas. La regla queda guardada en `describe-security-groups`. No abre un camino entre los dos procesos.

El frontend llama, por defecto, a `http://10.0.2.10:8000`. Esa dirección está dentro del CIDR privado y no hay ningún proceso escuchando ahí.

## Parar

```bash
just down
```

El emulador guarda la VPC en memoria. Al apagarlo, la red desaparece, incluida la regla que hayas agregado. `just up` la vuelve a crear sin esa regla.

```bash
just reset
```

borra los contenedores y levanta el entorno desde cero.
