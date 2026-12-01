# Diagnóstico del taller

Para quien facilita la sesión. El recorrido del estudiante está en el [README](../README.md). La separación entre el emulador y Docker está en [architecture.md](architecture.md).

Todos los comandos se ejecutan desde `taller_vpc/`.

## El entorno no arranca

```bash
docker info
just ps
just logs
```

Docker Desktop tiene que estar en marcha. Este taller publica `127.0.0.1:9297`, `127.0.0.1:8080` y `127.0.0.1:8000`. Si alguno está ocupado, cambia el puerto en un `.env` copiado desde `.env.example` y vuelve a levantar. `EMULATOR_PORT` tiene que ser el mismo en el proceso, en el health check y en la ruta `./.emulator/.aws/emulator/<puerto>/`.

`just up` espera como máximo 90 segundos a `GET /__admin/health`. Si se agota:

```bash
docker compose logs emulator
ls -la .emulator/.aws/emulator/9297
```

Tiene que aparecer `ca.pem` y, en el log, una línea cuyo mensaje es `emulator server information`. Sin ese archivo, `curl` del host no puede confiar en el HTTPS del emulador.

El contenedor del emulador corre como uid `1000` y escribe en `./.emulator`. Si el log dice que no puede escribir en `/home/emulator`, borra ese directorio y crea uno nuevo antes de subir:

```bash
rm -rf .emulator
mkdir -p .emulator
just up
```

La imagen reserva 2 GiB, que es el límite que documenta AWS. Si el contenedor sale con código 137, Docker se quedó sin memoria. El estado emulado se pierde con ese corte.

La imagen elige el RPM `aarch64` o `x86_64` con `TARGETARCH`. En esta máquina es Apple Silicon. Una imagen construida para la otra arquitectura no arranca: vuelve a construir con `docker compose build --no-cache emulator`.

## El aprovisionamiento falla

```bash
just ps
./scripts/wait-for-emulator.sh
just provision
```

`just provision` corre Ansible en un contenedor que comparte la red del emulador. El servicio `ansible` no queda levantado con `just up`; Compose lo crea al vuelo porque está en el perfil `tools`.

Si `get-caller-identity` no devuelve la cuenta `000000000000`, el playbook se detiene. Revisa que el contenedor tenga `AWS_ENDPOINT_URL=https://127.0.0.1:9297` y los archivos de `./.emulator/.aws/emulator/9297/`. Una variable `AWS_ACCESS_KEY_ID` en el entorno de ese contenedor pisaría la clave del emulador. El `compose.yaml` no la define.

Un `NotImplemented` o un HTTP 501 quiere decir que esa operación de EC2 no está en esta versión del emulador. No la reemplaces por otra a ciegas: anota la operación y mira el log. El playbook solo necesita crear y describir VPC, subredes, Internet Gateway, asociación del gateway, tablas de rutas, rutas, asociación de tabla y security groups, más `sts get-caller-identity`.

La segunda ejecución de `just provision`, con el emulador todavía vivo, tiene que terminar sin crear otra VPC. Si aparecen dos VPC `10.0.0.0/16`, el `describe` no está encontrando la primera. Mira si el filtro por tag `Name` devolvió una lista vacía en el log de Ansible.

## La página y el backend no cuentan lo mismo

Es el estado inicial del taller.

| Comprobación | Resultado esperado al empezar |
|---|---|
| `curl -s http://127.0.0.1:8080/` | HTTP 200 y el texto `No encontré al BK` |
| `curl -s http://127.0.0.1:8000/health` | `Hello from BK!` |
| `just aws ec2 describe-security-groups --filters Name=group-name,Values=backend-sg` | el grupo existe y no tiene entrada TCP 8000 desde `frontend-sg` |

`describe-vpcs` también lista la VPC por defecto del emulador, `172.31.0.0/16`. La del taller es `workshop-vpc`. Si un estudiante describe la tabla principal de la VPC por defecto, va a ver una ruta `0.0.0.0/0` que no es la de `public-rt`.

Al empezar, la página muestra `No encontré al BK` aunque `curl` al puerto 8000 ya responda. Después de autorizar TCP 8000 desde `frontend-sg`, recargar <http://localhost:8080> debe mostrar `conectado` y `Hello from BK!`.

Si la regla está y la página no cambia, mira el log del frontend:

```bash
docker compose logs --tail 40 frontend
```

`security group check failed` indica que el contenedor no leyó las credenciales del emulador o no alcanzó `https://emulator:9297`. `backend-sg does not allow` indica que la regla todavía no está. `backend unreachable` indica que falló `http://backend:8000/health`.

`just reset` deja otra vez el mensaje inicial, porque la regla vive en la memoria del emulador. Hay que autorizarla de nuevo. No hace falta exportar `BACKEND_URL`.

Si el backend no responde en el host:

```bash
docker compose ps backend
docker compose logs backend
docker compose exec backend python -c "import os,urllib.request; print(urllib.request.urlopen('http://127.0.0.1:%s/health' % os.environ['PORT']).read())"
```

Tiene que escuchar en `0.0.0.0`, no en `127.0.0.1` dentro del contenedor. El puerto publicado y `PORT` tienen que coincidir.

## El CLI del estudiante mezcla la salida

`just aws` ejecuta `docker compose run`. La salida del comando de AWS va a stdout. Los avisos de Compose van a stderr. Una sustitución `$(just aws ... --output text)` se queda con el id si Compose no escribe en stdout. Si el id llega con texto de más, repite el comando sin la sustitución y copia el `GroupId` a mano.

## Después de un reinicio no hay VPC

Es el comportamiento del emulador, no un fallo de Ansible. `just restart` y `just down` paran el proceso, y con él la memoria.

```bash
just up
```

o, si los contenedores ya están sanos:

```bash
just provision
```

`just reset` además borra contenedores huérfanos. No borra las imágenes. `./.emulator` puede conservar un certificado viejo; el siguiente arranque lo vuelve a escribir. Si el health check confía en un `ca.pem` que ya no corresponde, borra `./.emulator` y levanta de nuevo.

La regla que un estudiante haya agregado desaparece con la memoria del emulador. El playbook no la restaura: ese es el enunciado del ejercicio.
