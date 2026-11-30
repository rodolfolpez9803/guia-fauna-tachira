# Supabase — Guía digital de fauna del Táchira

## Estado

La migración SQL inicial ya fue ejecutada y verificada por el equipo en el proyecto Supabase. Esta versión de la guía añade una conexión web real en `pages/observaciones.html`.

## Arquitectura

- **GitHub / GitHub Pages:** código fuente y alojamiento de la web estática.
- **Supabase Auth:** inicio de sesión de integrantes invitados.
- **Supabase PostgreSQL:** catálogo y observaciones compartidas.
- **Supabase Storage:** bucket privado `fauna-evidencias` preparado para fotografías.

## Tablas del esquema `public`

`profiles`, `fauna_groups`, `species`, `sources`, `species_sources`, `localities`, `observations` y `observation_photos`.

## Archivos de conexión

- `../js/supabase-config.js`: Project URL y publishable key pública del proyecto.
- `../js/supabase-client.js`: inicializa el cliente global `window.faunaSupabase`.
- `../js/observaciones.js`: autenticación, carga y envío de observaciones, exportación CSV/JSON, importación de respaldos y revisión administrativa.
- `../css/supabase.css`: estilos del panel de sesión y estado de sincronización.
- `../pages/observaciones.html`: interfaz de inicio de sesión y registro compartido.

La biblioteca `@supabase/supabase-js` v2 se carga desde jsDelivr como script CDN. La documentación oficial muestra el uso de CDN y `createClient`: https://supabase.com/docs/reference/javascript/installing

## Inicio de sesión

No hay registro público en la interfaz. El administrador invita a los integrantes desde Supabase → Authentication → Users. El trigger `on_auth_user_created_profile` crea automáticamente el perfil de equipo con rol `member` y estado activo. La cuenta administradora debe conservar el rol `admin`.

La página usa `signInWithPassword`, `getSession`, `onAuthStateChange` y `signOut({ scope: 'local' })`. Documentación: https://supabase.com/docs/reference/javascript/auth-signinwithpassword

## Observaciones compartidas

- Los miembros autenticados y activos consultan las observaciones del equipo.
- Los registros nuevos se insertan con `submitted_by` y `review_status` asignados por PostgreSQL (`auth.uid()` y `pendiente`).
- Los miembros pueden borrar sus registros pendientes.
- El administrador puede revisar registros mediante `public.review_observation` y eliminar cuando corresponda.
- Exportación de los datos compartidos a CSV o JSON.
- Importación de archivos JSON antiguos y transferencia de los datos `localStorage` presentes en el navegador actual.

## Ejecución local

1. Extraer el proyecto.
2. Abrir la carpeta en Visual Studio Code.
3. Ejecutar `INICIAR.bat` o `python -m http.server 8000` desde la carpeta raíz.
4. Entrar en `http://localhost:8000/pages/observaciones.html`.
5. Iniciar sesión con una cuenta que haya sido invitada y tenga un perfil activo.

Se requiere Internet para el CDN y para la comunicación con Supabase. No abrir desde `file://`.

## Seguridad

- La publishable key está diseñada para estar en el código cliente. No es una contraseña.
- Nunca colocar una `sb_secret_`, `service_role` o contraseña de PostgreSQL en HTML, CSS, JavaScript o repositorios públicos.
- La protección de datos depende de RLS, políticas y privilegios SQL, no de ocultar la publishable key.
- No habilitar registro público para los miembros sin revisar antes el trigger que crea perfiles activos; las cuentas del equipo se administran por invitación.
- No guardar direcciones exactas ni coordenadas de viviendas.
- El bucket de evidencias es privado. La interfaz todavía no implementa la carga de imágenes; se añadirá después.

## Diagnóstico si no conecta

1. Comprobar que `js/supabase-config.js` tenga la URL y publishable key correctas.
2. Comprobar que el esquema `public` esté habilitado en la Data API.
3. Revisar que las tablas `fauna_groups` y `observations` estén expuestas para la Data API y mantengan sus grants.
4. Comprobar que RLS esté activo y las políticas instaladas.
5. Iniciar sesión con una cuenta Auth que tenga un perfil activo en `public.profiles`.
6. Consultar la consola del navegador si el CDN no carga.

## Prueba funcional sugerida

1. Sin sesión: el formulario compartido permanece oculto.
2. Con sesión admin: se muestra el perfil Administrador y los registros.
3. Guardar un registro de prueba con una localidad genérica identificada como prueba.
4. Comprobarlo en Table Editor → `observations`.
5. Probar en una sesión de integrante que el registro compartido aparece.
6. Como admin, aprobarlo o solicitar corrección.
7. Eliminar el registro de prueba al finalizar.

No se deben inventar observaciones para el diagnóstico académico. Los registros de prueba se deben borrar.
