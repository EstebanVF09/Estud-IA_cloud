# Taller 2 · Auditoría de un repositorio Terraform

Revisas un repositorio que no escribiste. Clasificas lo que encuentren las herramientas y corriges al menos tres hallazgos. El trabajo cabe en esta carpeta: los comandos se ejecutan aquí.

Duración: 30 minutos mas o menos. Entregas `plantilla_hallazgos.md` completa, al menos tres commits de corrección y un párrafo de lo que quedó pendiente.

Hace falta Terraform 1.10 o superior, `tflint` y `checkov`. Si no los tienes instalados, usa un contenedor que traiga las dos herramientas. Este taller usa el código local. Una cuenta en la nube queda fuera.

## 1. Leer (1 min)

Lee este archivo y recorre los `.tf` de la carpeta.

## 2. Registrar la salida (7 min)

```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
tflint --init
tflint
checkov -d .
```

Guarda la salida de cada comando. `fmt -check` devuelve un código distinto de cero cuando el formato cambia. Anota ese resultado.

## 3. Clasificar (5 min)

Cada hallazgo entra en `plantilla_hallazgos.md`.

| Riesgo | Ejemplo de lectura |
|---|---|
| Alto | Un secreto queda visible o un acceso queda abierto de más |
| Medio | Falta un límite que evita un cambio accidental |
| Bajo | El código funciona y se lee peor de lo necesario |

## 4. Corregir tres hallazgos (10 min)

Empieza por los de riesgo alto. Cada corrección es pequeña y va en su propio commit. El mensaje nombra el hallazgo que corrige.

## 5. Comparar (2 min)

Vuelve a ejecutar las cuatro herramientas. Completa la tabla de antes y después y el párrafo de lo pendiente.

## Límites

El plan se puede leer. `apply` queda fuera de este taller. Las credenciales reales quedan fuera del repositorio y de los archivos de ejemplo.
