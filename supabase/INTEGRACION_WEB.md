# Integración web con Supabase — Guía de fauna del Táchira

## Estado de esta versión

La página `pages/observaciones.html` ya está conectada al cliente Supabase JS v2 mediante CDN. La configuración pública se encuentra en `js/supabase-config.js`.

- Proyecto Supabase: configurado con Project URL y publishable key.
- Inicio de sesión: correo y contraseña para usuarios invitados por el administrador.
- Registro público: deshabilitado en la interfaz. El administrador invita a los integrantes desde Authentication → Users.
- Perfil: se consulta `public.profiles`; el usuario debe estar activo y tener rol `member` o `admin`.
- Observaciones: inserción, lectura compartida, eliminación según las políticas RLS y moderación administrativa mediante `review_observation`.
- Exportación: CSV y JSON de datos recuperados de la base de datos.
- Migración local: permite transferir los registros antiguos guardados en `localStorage` o en respaldos JSON al sistema compartido.

## Archivos

- `js/supabase-config.js`: URL y publishable key. Es información pública y puede estar en el cliente. Nunca incluir aquí `sb_secret_`, `service_role` ni contraseña PostgreSQL.
- `js/supabase-client.js`: crea `window.faunaSupabase` con `supabase-js`.
- `js/observaciones.js`: autenticación, lectura, escritura, exportación, importación y moderación de observaciones.
- `css/supabase.css`: estilos del panel de acceso y registros compartidos.
- `pages/observaciones.html`: formulario y panel de sesión.

## Cómo ejecutar localmente

1. Extraer todo el proyecto.
2. Abrir la carpeta en Visual Studio Code.
3. Ejecutar `INICIAR.bat` o `python -m http.server 8000` desde la carpeta raíz.
4. Abrir `http://localhost:8000/pages/observaciones.html`.
5. Iniciar sesión con una cuenta invitada y activa del equipo.

Se requiere Internet para cargar `@supabase/supabase-js` desde jsDelivr y para comunicarse con Supabase.

## Invitar a integrantes

El administrador invita a cada integrante desde Supabase → Authentication → Users → Add user / Invite user. El trigger `on_auth_user_created_profile` crea el perfil con rol `member` y estado activo. No se ofrece registro público en la página para evitar que visitantes no autorizados se incorporen al equipo.

## Privacidad y seguridad

- La publishable key es pública y está diseñada para aplicaciones cliente. La seguridad depende de RLS y de los privilegios SQL.
- Nunca usar una secret key ni `service_role` en HTML o JavaScript público.
- Las observaciones solo se leen desde una sesión autenticada con un perfil activo.
- Los usuarios miembros solo pueden borrar sus observaciones pendientes; el administrador puede borrar registros según las políticas existentes.
- Solo `admin` puede aprobar, rechazar o solicitar correcciones mediante la función `review_observation`.
- No registrar direcciones exactas, coordenadas de viviendas ni datos personales.
- Las fotografías de evidencia no se cargan todavía desde el formulario web. El bucket privado y la tabla de metadatos ya existen; la carga de imágenes se añadirá en una etapa posterior.

## Pruebas manuales recomendadas

1. Abrir la página de observaciones sin iniciar sesión: el formulario debe permanecer oculto y debe mostrarse el acceso.
2. Iniciar sesión como administrador: debe mostrarse el panel de registros y el rol Administrador.
3. Guardar una observación de prueba con datos ficticios marcados claramente como prueba, y borrarla luego.
4. Abrir la misma página en otro navegador e iniciar sesión con un segundo usuario activo: debe aparecer el mismo registro.
5. Como administrador, aprobar o solicitar corrección a una observación de prueba.
6. Cerrar sesión: el panel compartido debe ocultarse.

## Requisitos de Supabase

- El esquema `public` debe estar habilitado en la Data API.
- Las tablas expuestas deben conservar los privilegios SQL y las políticas RLS instaladas por la migración.
- Las cuentas del equipo deben existir en Auth y tener un perfil activo.
