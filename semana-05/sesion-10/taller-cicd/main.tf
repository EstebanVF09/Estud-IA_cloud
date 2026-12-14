resource "local_file" "mensaje" {
  content  = var.mensaje
  filename = "${path.module}/salida.txt"
}
