# Taller 1 · Sandbox de Terraform

Lees un código que ya existe, agregas IAM, red y una base de datos, y revisas el plan. El taller termina en `terraform plan`.

Duración: 15 minutos. Entregas la captura del plan y dos frases sobre la relación entre la EC2 y la RDS.

## Cuenta y entorno

Abre el [sandbox de Terraform](https://developer.hashicorp.com/terraform/sandbox). Hace falta una cuenta gratuita de HashiCorp. El sandbox trae Terraform, Docker y LocalStack. El archivo `localstack_overrides.tf` apunta el provider a LocalStack.

Antes de la clase, el docente comprueba que ese sandbox acepta EC2, IAM, VPC y RDS. Si RDS no entra en el plan, ese bloque queda como demostración del docente.

El `main.tf` del sandbox se conserva. Estos archivos se copian al lado.

## Paso 1 · Leer el código (5 min)

En el código inicial identifica el bloque `provider`, el recurso `aws_instance` y el `output`.

```bash
terraform init
terraform plan
```

El plan describe la instancia que ya venía en el sandbox.

## Paso 2 · IAM y red (5 min)

Copia `iam.tf` y `red.tf` junto al `main.tf`.

Dentro del `aws_instance` que ya existe, agrega el perfil y la red nueva:

```hcl
iam_instance_profile   = aws_iam_instance_profile.ec2.name
subnet_id              = aws_subnet.publica.id
vpc_security_group_ids = [aws_security_group.ec2.id]
```

`aws_security_group.ec2` está en `rds.tf`. Si todavía no copiaste ese archivo, deja esta línea para el paso 3.

## Paso 3 · RDS y plan (5 min)

Copia `rds.tf` y `variables.tf`.

La contraseña viaja en el entorno:

```bash
export TF_VAR_db_password='una-clave-de-practica'
terraform fmt
terraform validate
terraform plan
```

En el plan, la contraseña aparece como `(sensitive value)`.

## Qué debe mostrar el plan

Recursos con `+ create`:

- `aws_iam_role.ec2`
- `aws_iam_role_policy_attachment.lectura`
- `aws_iam_instance_profile.ec2`
- `aws_vpc.taller`
- `aws_subnet.publica`
- `aws_internet_gateway.taller`
- `aws_route_table.publica`
- `aws_route_table_association.publica`
- `aws_subnet.rds_a` y `aws_subnet.rds_b`
- `aws_db_subnet_group.taller`
- `aws_security_group.ec2` y `aws_security_group.rds`
- `aws_db_instance.taller`

La instancia que ya existía aparece como `~ update` cuando recibe el perfil, la subred y el security group.

## Qué entregar

Una captura del plan y dos frases: qué puede hacer la EC2 con la RDS y qué recurso del plan es el más costoso.

## Cierre

Explica por qué el security group de la RDS acepta el puerto 5432 solo desde `aws_security_group.ec2`.
