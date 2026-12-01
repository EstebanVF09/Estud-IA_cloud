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
