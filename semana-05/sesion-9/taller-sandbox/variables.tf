variable "db_password" {
  description = "Contraseña de la base de datos. Llega por TF_VAR_db_password."
  type        = string
  sensitive   = true
}
