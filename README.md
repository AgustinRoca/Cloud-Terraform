# Cloud-Terraform

Archivos Terraform (Infrastructure as Code) que despliegan en Google Cloud parte de la arquitectura planteada en el TP2 de
Cloud Computing (ITBA, primer cuatrimestre de 2022) para la aplicación que genera caras con StyleGAN2. El código de la
aplicación está en [Cloud-Final](https://github.com/AgustinRoca/Cloud-Final).

Autores: Agustín Roca ([@AgustinRoca](https://github.com/AgustinRoca)), Lucía Torrusio
([@luciatorrusio](https://github.com/luciatorrusio)), Luciana Diaz Kralj ([@lulydk](https://github.com/lulydk)) y
Nicolás Britos ([@nicobritos](https://github.com/nicobritos)).

**Estado:** trabajo práctico terminado, sin mantenimiento. En 2026 se agregaron la regla de firewall para los health checks
y los permisos de la cuenta de servicio de las instancias, se quitaron sus IP externas y el template de las instancias
pasó a crearse antes de borrar el anterior. Lo que sigue sin funcionar está en
[Limitaciones conocidas](#limitaciones-conocidas).

## Recursos

- APIs del proyecto (Compute Engine, Cloud Functions, Container Registry, Cloud Build).
- Red VPC con una subred para las GPUs, una regla de firewall para los health checks, Cloud Router y Cloud NAT.
- Grupo de instancias administrado (MIG) regional con GPU NVIDIA T4 sobre Ubuntu 18.04, sin IP externas, con health
  check y autohealing (ver [Limitaciones conocidas](#limitaciones-conocidas)).
- Cuenta de servicio de las instancias, con permisos para leer y publicar en Pub/Sub y leer de Cloud Storage.
- Tópico y suscripción de Pub/Sub para la cola de tareas.
- Container Registry.
- Load balancer HTTPS serverless con Network Endpoint Groups hacia los servicios de Cloud Run (`image-service` y
  `gpu-service`).
- Una Cloud Function que manda un mail cuando se sube un archivo a un bucket de Cloud Storage.

## Cambios en la arquitectura

- Al implementar el load balancer, notamos que API Gateway todavía no es una opción como endpoint. Por eso creamos
  Network Endpoint Groups con las instancias de Cloud Run de cada servicio, y el load balancer redirige hacia ellos.
- Añadimos una Cloud Function sobre un bucket de Cloud Storage que se dispara al subir un archivo y manda un mail
  avisando.

  ![Mail enviado por Cloud Functions](./terraform-gcp/resources/mail.PNG)

## Estructura

| Ruta | Contenido |
| --- | --- |
| `terraform-gcp/main.tf` | Red, cuenta de servicio y llamadas a los módulos |
| `terraform-gcp/load_balancer.tf` | Load balancer, NEGs y URL map |
| `terraform-gcp/locals.tf` | Dominio, entorno y lista de servicios de Cloud Run |
| `terraform-gcp/variables.tf` | Proyecto, región, zonas y datos del mail de alerta |
| `terraform-gcp/modules/` | Módulos: `cloud_function`, `container_registry`, `gpu_instance_group`, `health_check`, `nat`, `pull_pubsub` |
| `terraform-gcp/resources/warning_trigger_scripts/` | Código Python 3.9 de la Cloud Function |

## Funciones y meta-argumentos de Terraform usados

- Funciones: [format](https://www.terraform.io/language/functions/format),
  [timestamp](https://www.terraform.io/language/functions/timestamp),
  [formatdate](https://www.terraform.io/language/functions/formatdate),
  [can](https://www.terraform.io/language/functions/can),
  [toset](https://www.terraform.io/language/functions/toset).
- Meta-argumentos: [depends_on](https://www.terraform.io/language/meta-arguments/depends_on),
  [for_each](https://www.terraform.io/language/meta-arguments/for_each),
  [lifecycle](https://www.terraform.io/language/meta-arguments/lifecycle).

## Limitaciones conocidas

Esta configuración nunca se desplegó junto con la aplicación, y tiene problemas que no se corrigieron (varios están en
código de otros integrantes del grupo, que queda como lo escribieron):

- Las instancias arrancan Ubuntu 18.04 sin script de inicio, drivers ni aplicación, así que nada responde el health
  check en el puerto 8080. El autohealing las recrea cada pocos minutos, y las tres GPU T4 se cobran todo el tiempo.
  Para probar la infraestructura sin la aplicación conviene bajar `target_size` a 0.
- No coincide con [Cloud-Final](https://github.com/AgustinRoca/Cloud-Final), así que no lo despliega:
  - el tópico y la suscripción son `To-Do` y `tasks-subscription`, mientras que la aplicación usa `task`, `task-sub`,
    `task_response` y `task_response-sub`, y el tópico de respuestas no se crea;
  - el load balancer apunta a servicios de Cloud Run `image-service` y `gpu-service`, mientras que la aplicación
    despliega `imageservice` y `gpuservice` detrás de API Gateway;
  - el proyecto por defecto (`innocenceproject-355019`) no es el que usa la aplicación.
- El nombre del bucket de código incluye `timestamp()`, así que cada `plan` reemplaza el bucket y la Cloud Function.
- La Cloud Function recibe `(event, context)`, así que el mail muestra el evento entero como "bucket" y el contexto como
  "added object", en vez de `event['bucket']` y `event['name']`. Si el envío falla, solo imprime el error.
- `google_storage_bucket_iam_policy` reemplaza toda la política de IAM de cada bucket por un único `legacyBucketOwner`,
  y saca los permisos que el proyecto da por defecto a owners, editors y viewers.
- El bucket que dispara la Cloud Function (`images-<proyecto>`) no lo crea Terraform: tiene que existir antes.
- La contraseña del mail queda en el estado de Terraform y en las variables de entorno de la función, a la vista de
  quien pueda ver la función.
- El certificado administrado para `dev.innocenceproject.com` solo se emite si el DNS de ese dominio apunta al load
  balancer.
- Container Registry ya no existe (lo reemplazó Artifact Registry), y el runtime `python39` y Ubuntu 18.04 ya no
  tienen soporte.

## Requisitos

- Terraform 1.x
- La CLI `gcloud` y un proyecto de GCP con facturación habilitada y cuota de GPU T4 en `us-central1`

## Uso

La Cloud Function manda el mail desde una cuenta de Gmail. La cuenta, su contraseña de aplicación y los destinatarios
se pasan como variables de Terraform:

```bash
export TF_VAR_alert_sender_email="cuenta@gmail.com"
export TF_VAR_alert_sender_password="contraseña de aplicación"
export TF_VAR_alert_receiver_emails="uno@example.com,otro@example.com"
export TF_VAR_bucket_owner_email="vos@gmail.com"
```

El proyecto se elige con la variable `project_name` (por defecto `innocenceproject-355019`). `bucket_owner_email` es la cuenta de Google
que recibe el rol `roles/storage.legacyBucketOwner` sobre el bucket de la Cloud Function.

El proyecto de GCP original ya no existe, así que para desplegarlo hace falta un proyecto propio.

```bash
cd terraform-gcp
gcloud auth application-default login
terraform init
terraform validate
terraform plan -var project_name=<id-del-proyecto>
terraform apply -var project_name=<id-del-proyecto>
```

El estado se guarda localmente (`backend "local"`).

## Licencia

[MIT](LICENSE)
