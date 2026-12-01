# Arquitectura del taller

Este directorio es un laboratorio local. No crea recursos en una cuenta de AWS.

Hay dos redes que no se tocan:

1. La red que el emulador guarda en memoria y expone por su API de EC2.
2. La red de Docker, donde corren el frontend y el backend.

Un security group del emulador no filtra paquetes entre contenedores. Una tabla de rutas del emulador no enruta ese tráfico. El frontend igual consulta `backend-sg` en la API y solo muestra la respuesta del backend cuando la regla TCP 8000 desde `frontend-sg` existe.

## Componentes

```text
Host
  navegador  --> 127.0.0.1:8080   frontend
  curl       --> 127.0.0.1:8000   backend
  just aws   --> contenedor ansible
                     |
                     | comparte el namespace de red
                     v
                 emulator  127.0.0.1:9297  HTTPS

Docker network "apps"
  frontend --http://backend:8000--> backend
  frontend --https://emulator:9297--> emulator API, lee backend-sg

Memoria del emulador
  VPC 10.0.0.0/16
    public-subnet  10.0.1.0/24 --> public-rt --> 0.0.0.0/0 --> workshop-igw
    private-subnet 10.0.2.0/24 --> tabla principal, solo ruta local
    frontend-sg
    backend-sg     sin entrada TCP 8000 desde frontend-sg
```

| Pieza | Responsabilidad |
|---|---|
| `emulator/` | Imagen del [AWS Emulator](https://docs.aws.amazon.com/emulator/latest/userguide/getting-started-docker.html). Elige el RPM `aarch64` o `x86_64` según la arquitectura de la imagen. |
| `apps/backend` | API mínima. `GET /health` devuelve `{"status":"ok","message":"Hello from BK!"}`. |
| `apps/frontend` | Página del taller. Lee la regla en el emulador y, si está, muestra la respuesta de `http://backend:8000`. Un fallo no se muestra como traza. |
| `ansible/` | Crea la VPC, las dos subredes, el Internet Gateway, la tabla pública y los dos security groups. No agrega la regla del ejercicio. |
| `justfile` | Arranque, aprovisionamiento, CLI, parada y reinicio. |
| `scripts/wait-for-emulator.sh` | Espera `GET /__admin/health` antes de ejecutar Ansible. |

`compose.yaml` es el archivo que usa Docker Compose. El `Dockerfile` suelto que había en la raíz del taller pasó a `emulator/Dockerfile`.

## Emulador

El proceso escucha HTTPS en el puerto `9297`, en `0.0.0.0` dentro del contenedor. En el host el puerto se publica solo en `127.0.0.1`.

Al arrancar escribe, bajo su `HOME`:

| Archivo | Uso |
|---|---|
| `.aws/emulator/9297/emulator_credentials` | Access key de esta ejecución |
| `.aws/emulator/9297/config` | Región `us-east-1`, endpoint y certificado |
| `.aws/emulator/9297/ca.pem` | CA para confiar en el HTTPS del emulador |

Esos archivos viven en `./.emulator`, que no se versiona. El volumen no guarda la VPC. La documentación de AWS dice que el estado de los recursos está en memoria y que, al detener el proceso, se pierde. `just down` y `just reset` tiran esa memoria. `just up` vuelve a crear la red.

La cuenta del emulador es `000000000000`. El playbook se detiene si `aws sts get-caller-identity` devuelve otra cuenta, para no crear recursos en AWS real.

El contenedor de Ansible usa `network_mode: service:emulator`. Así `https://127.0.0.1:9297` es el emulador, y el certificado, emitido para `127.0.0.1`, coincide con el nombre al que llama el CLI. Un endpoint `https://emulator:9297` falla la verificación del nombre aunque el paquete llegue.

El CLI dentro de ese contenedor recibe:

- `AWS_ENDPOINT_URL`
- `AWS_SHARED_CREDENTIALS_FILE`
- `AWS_CONFIG_FILE`
- `AWS_CA_BUNDLE`
- `AWS_REGION` y `AWS_DEFAULT_REGION`
- `AWS_EC2_METADATA_DISABLED`
- `AWS_DISABLE_HOST_PREFIX_INJECTION`

No recibe access keys de la máquina anfitriona. Cada arranque del emulador genera una clave nueva.

La comprobación de salud es `GET /__admin/health` con `ca.pem`. Responde `ok`.

## Recursos que Ansible crea

Las tareas están en `ansible/roles/aws_network/tasks/`. Antes de cada `create-*` hay un `describe-*`. Si el recurso ya está, se reutiliza su id.

| Recurso | Clave de búsqueda | Qué queda hecho |
|---|---|---|
| VPC | tag `Name=workshop-vpc` y CIDR `10.0.0.0/16` | la VPC |
| Subred pública | VPC + `10.0.1.0/24` | subred en `us-east-1a` |
| Subred privada | VPC + `10.0.2.0/24` | subred en `us-east-1a` |
| Internet Gateway | tag `Name=workshop-igw` | creado y asociado a la VPC |
| Tabla pública | tag `Name=public-rt` | ruta `0.0.0.0/0` hacia el gateway, asociada a la subred pública |
| `frontend-sg` | nombre dentro de la VPC | el grupo, sin reglas de entrada agregadas por el playbook |
| `backend-sg` | nombre dentro de la VPC | el grupo, sin la entrada TCP 8000 desde `frontend-sg` |

No hay una tabla de rutas privada. La subred privada sigue en la tabla principal de `workshop-vpc`, que solo tiene la ruta local `10.0.0.0/16`. El ejercicio no pide crearla.

El emulador también crea una VPC por defecto, `172.31.0.0/16`, con subredes, un Internet Gateway y una ruta `0.0.0.0/0` en su tabla principal. No es la red del taller. Ansible la deja intacta y busca `workshop-vpc` por tag y por CIDR.

Tampoco hay instancias del taller. `RunInstances` no responde `NotImplemented`: sin `ImageId` el emulador pide ese parámetro. Este playbook no llama a esa operación. Una instancia creada ahí seguiría siendo un objeto de la API, no el contenedor del frontend ni el del backend.

Si alguien ya agregó la regla del ejercicio y el emulador sigue vivo, un nuevo `just provision` no la borra. `just reset` sí, porque apaga el proceso y la memoria vuelve a empezar vacía.

## Aplicaciones

El backend escucha en `0.0.0.0` y en el puerto `PORT` (`8000` si no se cambia). Solo `GET /health` devuelve el JSON del taller.

El frontend escucha en `8080`. En cada `GET /` hace dos comprobaciones:

1. Describe `frontend-sg` y `backend-sg` en el emulador. La regla esperada es TCP `8000` desde el grupo del frontend.
2. Si esa regla está, llama a `BACKEND_URL` (`http://backend:8000` si no se cambia) con un timeout de 2 segundos.

El estado es `conectado` y la página muestra `message` solo cuando las dos responden. Si falta la regla, el emulador no contesta o el backend no devuelve el JSON, el estado es `sin conexión` y el texto es `No encontré al BK`. La traza queda en el log del contenedor. El navegador no la recibe.

El certificado del emulador está emitido para `127.0.0.1`. El frontend llega al servicio por el nombre `emulator`, así que verifica la llamada con `verify=False`. Las credenciales salen del archivo que el emulador escribe en `./.emulator`, montado solo para lectura. `just reset` genera otras credenciales y borra la regla. La página vuelve al mensaje inicial hasta que el estudiante autoriza la entrada otra vez.

## Qué no afirma este entorno

- No hay instancias EC2 ejecutándose en las subredes.
- El Internet Gateway no da salida a internet a los contenedores.
- Los security groups no aceptan ni rechazan el tráfico de Docker. La página consulta la regla en la API y después muestra la respuesta que ya puede obtener por la red de Docker.
- El estado de EC2 no sobrevive a `docker compose down`, `just down` ni a un reinicio del emulador.
- El emulador cubre una sola región por proceso. Aquí es `us-east-1`.
- Una operación EC2 no implementada responde HTTP 501 `NotImplemented`. El aprovisionamiento usa solo las operaciones de la tabla de arriba, más `Describe*` y `GetCallerIdentity`.
