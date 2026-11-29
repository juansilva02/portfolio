# Operación de demos en zuzudev.com

Infraestructura migrada el 28 de noviembre de 2026; pendiente el cierre de pruebas funcionales OAuth y Minecraft. No retirar `.pro` todavía.

## Topología actual

```mermaid
flowchart TD
  DNS[Cloudflare DNS: zuzudev.com] --> Portal[demo.zuzudev.com · Vercel]
  DNS --> Front[empresa.demo.zuzudev.com · Vercel compartido]
  Portal --> Altas[auth-demos.zuzudev.com · Tunnel]
  Front --> Gateway[api-demos.zuzudev.com · Tunnel]
  Altas --> Nginx[Nginx local HTTPS :9444]
  Gateway --> Nginx
  Nginx --> Broker[Broker OAuth y registro SQLite]
  Broker --> Cola[Registro de aprovisionamiento]
  Cola --> Worker[Worker · máximo 15 demos]
  Worker --> API[API por empresa]
  Worker --> DB[PostgreSQL por empresa]
  Nginx --> API
  API --> DB
  API --> Archivos[Uploads y comprobantes privados por empresa]
```

Hostinger conserva el registro y el correo. Nameservers: `anuj.ns.cloudflare.com`, `harmony.ns.cloudflare.com`. Cloudflare usa Full (strict). Los destinos Vercel y los registros de correo son DNS only; API/altas de demos y servicios web del VPS usan proxy. `_acme-challenge.demo` delega únicamente la validación wildcard a Vercel.

El certificado privado de Docker conserva el SNI `demo.zuzudev.pro`, con CA verificada. Los hosts públicos nuevos no dependen de conservar el DNS público de ese SNI. Para nuevas instalaciones, `setup.py` incluye ambos dominios en SAN; no reemplaza certificados que ya están en uso. La rotación de una instalación existente requiere coordinar Nginx, CA de las APIs y cloudflared.

La zona anterior de Hostinger también conserva destinos equivalentes durante la propagación; ya no es autoritativa. Se actualizó la caché de 1.1.1.1 y luego el portal respondió por DNS normal en esta máquina.

## Cambios aplicados

- URLs públicas, metadatos, sitemap, contacto y enlaces: `.com`, `info@zuzudev.com`.
- Portal Vercel separado y frontend compartido de empresas publicados bajo `.com`.
- Broker: `BROKER_ORIGIN` y `DEMO_PORTAL_ORIGIN` en `https://demo.zuzudev.com`; plantilla `https://{subdomain}.demo.zuzudev.com`.
- Nginx reconoce `.com` y `.pro`; API y altas nuevas tienen rutas del túnel con el Host original y TLS verificado.
- `configurar-tunel.ps1` preserva rutas existentes y añade/valida solamente API y altas `.com`; no publica el portal ni el wildcard por el túnel.
- Autreach conserva su número 56, contraseñas, datos, archivos y vencimiento. El cambio de origen se realizó con la herramienta explícita del repositorio ERP y fue confirmado por el worker.
- El worker usa resolutores públicos para las comprobaciones HTTPS, evitando respuestas negativas persistentes del DNS de la LAN.
- El ERP permanente usa `erp.zuzudev.com`; n8n, Tennis Star, stats y sitios de clientes tienen sus dominios `.com`. Los dominios de clientes externos como `avellanedaoro.com` no cambian.

## Verificación

`python demo-production/check_gateway.py` aprobó TLS, portal, encabezados y rechazo de host, empresa y SNI desconocidos. `nginx -t`, builds Vite de portfolio/portal, builds Vercel de ERP/demos y TypeScript aprobaron. El ERP tiene ocho pruebas del proxy y dos de migración de origen aprobadas.

Se verificaron HTTPS del portal, Autreach y servicios del VPS; los healthchecks de APIs respondieron 200 y el acceso de Autreach sin sesión devolvió 401. El endpoint del portal genera `https://demo.zuzudev.com/auth/signup/callback/google`. El usuario confirmó los dos retornos `.com` de demos en Google.

Las redirecciones Vercel de `.pro` a `.com` son temporales (307). API/webhooks anteriores se mantienen durante la transición. Las cookies son por host: volver a iniciar sesión al cambiar de dominio.

La simulación de renovación Certbot de los cuatro certificados del VPS aprobó, con recarga de Nginx configurada. El portal llegó al selector de cuentas de Google para `zuzudev.com` sin error de callback; falta completar el acceso con la cuenta del titular.

## Pendientes de cierre

1. Reingreso real con Google y persistencia de Autreach bajo `.com`; alta de otra empresa y prueba autenticada de archivos.
2. Confirmar `https://erp.zuzudev.com/auth/callback/google` en el cliente OAuth del ERP principal.
3. Confirmar destino y puerto de Minecraft; actualizar consumidores externos de webhooks/enlaces anteriores.
4. SMTP para códigos por correo y formulario de contacto; sigue deshabilitada el alta por correo. El buzón `info@zuzudev.com` está activo; falta prueba de entrega/recepción.
5. Retirar endpoints públicos `.pro` a los 30 días de validar el corte completo. No se activó eliminación automática; conservar los buzones anteriores por separado.

El registro completo, respaldos privados y procedimiento de retorno están en `docs/migracion-zuzudev-com-20261128.md` del repositorio ZuzuDev-ERP. Los respaldos, archivos de clientes, `.env`, Google JSON y claves permanecen fuera de GitHub.
