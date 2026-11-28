# Proxy REST de la práctica 3.3

Este proyecto publica un proxy HTTPS en Vercel. Las rutas `/api/*` se reescriben al backend desplegado en `https://vr-practica33.duckdns.org`. El proxy conserva el path `/api`, no define autenticación propia y deja que FastAPI responda CORS, incluido `OPTIONS`.

El dashboard debe abrir el WebSocket directamente en `wss://vr-practica33.duckdns.org/ws/monitor`. No se configura ni se admite un rewrite `/ws/*` en Vercel.

## Referencia para futuras publicaciones

1. En GitHub, crea un repositorio vacío llamado `vr-proxy` en tu cuenta. No agregues README, licencia ni `.gitignore` desde GitHub porque esos archivos ya están localmente.
2. Abre una terminal en esta carpeta. Comprueba que no haya secretos antes de preparar el commit:

   ```powershell
   git status --short
   git diff --check
   Get-ChildItem -Force -Recurse | Where-Object { $_.Name -match '^\.env($|\.)|\.pem$|\.key$|credentials|secrets|token' }
   ```

   La última comprobación debe mostrar solo el `.gitignore` si encuentra nombres coincidentes. No añadas `.env`, credenciales, tokens o claves privadas.

3. Añade el remoto únicamente cuando decidas publicar, sustituyendo el marcador por tu usuario:

   ```powershell
   git remote add origin https://github.com/USUARIO_GITHUB/vr-proxy.git
   git add .gitignore README.md index.html vercel.json tests
   git commit -m "Prepare Vercel REST proxy"
   git push -u origin main
   ```

   Si tu rama local no se llama `main`, revisa `git branch --show-current` y usa ese nombre. El asistente no ha configurado el remoto ni publicado este repositorio.

4. En Vercel, elige **Add New → Project**, importa `USUARIO_GITHUB/vr-proxy`, deja **Framework Preset: Other** y usa la configuración de build predeterminada (no requiere comando de build ni variables de entorno). Selecciona **Deploy**.
5. Copia el dominio HTTPS asignado por Vercel. Las llamadas del frontend se harán a `https://PROYECTO.vercel.app/api/...`; el navegador mantendrá ese URL mientras Vercel consulta el origen DuckDNS.
6. En el backend, configura `ALLOWED_ORIGINS` con el origen exacto de GitHub Pages, por ejemplo `https://USUARIO_GITHUB.github.io` (sin ruta del repositorio). No es necesario permitir el dominio Vercel como origen cuando el JavaScript se sirve desde GitHub Pages.

Vercel no requiere secretos para este rewrite. No agregues contraseñas, tokens ni certificados al repositorio ni como variables del proyecto.

## CORS, preflight y caché

El rewrite abarca todos los métodos HTTP y hace coincidir `/api/:path*`; no transforma el método, cuerpo JSON, query string ni cabeceras de la petición. Por eso `Authorization` y `Origin` deben llegar a FastAPI. El backend es quien valida Bearer y CORS; no dupliques cabeceras `Access-Control-*` en Vercel. Las reglas de respuesta añaden `no-store` para navegador, CDN de Vercel y otros intermediarios en todas las rutas `/api/*`, incluido `OPTIONS`.

La configuración no reescribe `/ws`. El monitor usa el endpoint WSS directo de DuckDNS; los rewrites externos de Vercel aquí son exclusivamente REST.

## Verificación local

Desde `vr-proxy` ejecuta las comprobaciones sin dependencias de terceros:

```powershell
python -m unittest discover -s tests -v
```

Estas pruebas validan el JSON y las reglas locales; no consultan ni modifican el deployment.

## Verificación de cambios futuros en Vercel

Ejecuta la prueba de solo lectura con PowerShell 7 o posterior. Usa el origen GitHub Pages exacto y la URL del deployment Vercel:

```powershell
./tests/probar-proxy.ps1 -VercelBaseUrl "https://PROYECTO.vercel.app" -PagesOrigin "https://USUARIO_GITHUB.github.io"
```

La prueba hace `OPTIONS /api/intentos` con `POST` y `Authorization,Content-Type` solicitados, después consulta `/api/health` y `/api/intentos/ultimos?limite=10`. Verifica status, `Access-Control-Allow-Origin`, métodos/headers permitidos, política `no-store` y que Vercel no reporte una respuesta `HIT`. La llamada al histórico es de lectura, pero muestra los datos reales permitidos por la API.

Para verificar también el reenvío de cuerpo JSON, método POST y Bearer sin automatizar escrituras, usa Postman sobre `https://PROYECTO.vercel.app` con el contrato de Swagger. Crea un intento de prueba y cancélalo inmediatamente con `PUT /api/intentos/{id}/cancelar` y el token devuelto por la creación. Esto persiste un intento cancelado real en RDS. No guardes ni compartas el token; usa una variable secreta local de Postman y elimina el intento solo mediante el procedimiento/API permitido (no se borra directamente de MySQL). No uses el endpoint de creación en una prueba automática de solo lectura.

Si el preflight falla, confirma que `ALLOWED_ORIGINS` en EC2 contiene exactamente el origen Pages y que FastAPI está activo. Si el header CORS no coincide, no lo arregles con una regla Vercel: corrige CORS en el backend. Si aparece cache hit o falta `no-store`, detén las pruebas con tokens hasta revisar los response headers de Vercel y del origen.

## Estado de producción confirmado

El proxy está publicado en Vercel como <https://vr-proxy-five.vercel.app> y su repositorio informado es <https://github.com/LlanderalArteaga/vr-proxy>. El usuario confirmó llamadas REST con datos de RDS, preflight CORS de POST/PUT, GET, `Access-Control-Allow-Origin` del sitio Pages y encabezados `no-store`/`CDN-Cache-Control: no-store`. El WSS del dashboard y del aula va directamente a Nginx en EC2; Vercel no proxya WebSockets.

El destino REST es `https://vr-practica33.duckdns.org`; el origen Pages autorizado es `https://llanderalarteaga.github.io`. No se guardan secretos de infraestructura en este repositorio. Los intentos #14 y #15 fueron evidencias de escritura/lectura de extremo a extremo realizadas por el usuario desde el aula; las instrucciones de prueba manual anteriores sirven para futuros cambios, no indican que el deployment actual siga pendiente.
