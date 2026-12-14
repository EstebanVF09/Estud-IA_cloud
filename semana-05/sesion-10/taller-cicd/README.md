# Taller 4 · CI/CD de Terraform en GitHub Actions

Completas un workflow que formatea, valida y planea en cada pull request, y aplica el plan guardado al llegar a `main`.

Duración: 15 minutos. Entregas el enlace al pull request, con el plan visible en un comentario, y el enlace a la ejecución del workflow que terminó bien.

El proyecto crea un archivo de texto con el provider `local`. Una cuenta en la nube queda fuera de este taller. Hace falta una cuenta de GitHub con permiso de escritura.

Crea un repositorio nuevo y pon el contenido de esta carpeta en la raíz. GitHub Actions solo lee `.github/workflows/` de la raíz del repositorio.

Las credenciales viven en secretos o en OIDC. Este repositorio guarda el código del taller.

## Qué hace el workflow

| Job | Cuándo corre | Qué completa el alumno |
|---|---|---|
| `plan` | En cada pull request y en cada push a `main` | `fmt -check`, `validate`, `plan -out=tfplan` y el comentario en el pull request |
| `apply` | En un push a `main`, después de `plan` | Descarga el artefacto `tfplan` y ejecuta `terraform apply -auto-approve tfplan` |

`concurrency` usa un solo grupo, `terraform`, para que dos ejecuciones esperen su turno.

## Bloques TODO

En `.github/workflows/terraform.yml` cada bloque pendiente imprime `TODO` y termina con `exit 1`. Sustituye ese bloque por el comando.

1. `terraform fmt -check -recursive`
2. `terraform validate`
3. `terraform plan -out=tfplan`
4. Un comentario en el pull request con el plan. La pista del archivo usa `gh pr comment`.
5. La descarga del artefacto `tfplan` en el job `apply`.
6. `terraform apply -auto-approve tfplan`

`terraform init -backend=false` ya está escrito en los dos jobs.

## Pull request de prueba

Crea el repositorio, cambia `default` de `mensaje` en `variables.tf` y abre un pull request hacia `main`. El comentario del plan aparece en esa conversación. Al hacer merge, el job `apply` usa el `tfplan` que subió `plan` en esa misma ejecución.

## Cierre

Explica por qué `apply` descarga `tfplan` en lugar de volver a ejecutar `plan`, y qué pasaría si dos merges corrieran a la vez con el grupo `concurrency` ausente.
