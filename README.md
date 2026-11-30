# Los vecinos que también tienen derecho a vivir

Guía educativa interactiva sobre la fauna que podemos encontrar en viviendas, patios y comunidades del estado Táchira.

## Tecnologías

- HTML5
- CSS3
- JavaScript nativo
- Supabase JS v2
- PostgreSQL (Supabase)

## Estructura

- `index.html`: portada.
- `pages/`: secciones principales.
- `fichas/`: fichas educativas por grupo animal.
- `especies/`: fichas de especies documentadas en fuentes regionales.
- `css/`: hojas de estilo.
- `js/`: scripts de navegación, catálogo, observaciones y conexión.
- `assets/`: ilustraciones locales.
- `supabase/`: migración SQL, consultas de verificación y documentación.

## Ejecutar localmente en Windows

1. Descarga y extrae el proyecto.
2. Abre esta carpeta en Visual Studio Code.
3. Ejecuta `INICIAR.bat` o utiliza la extensión Live Server.
4. La página principal se abrirá en `http://localhost:8000`.
5. La sección de registro está en `pages/observaciones.html`.

La autenticación y Supabase requieren conexión a Internet. Sirve el sitio mediante HTTP; no abras los archivos con `file://` para probar la autenticación.

## Publicar con GitHub Pages

Este proyecto es un sitio estático: no requiere Node.js, un proceso de compilación ni un servidor propio. Los enlaces internos son relativos y el archivo `.nojekyll` evita que GitHub Pages intente procesar el sitio con Jekyll.

1. Crea un repositorio llamado `guia-fauna-tachira`.
2. Sube **el contenido de esta carpeta** a la raíz del repositorio; `index.html` debe quedar en la raíz.
3. En GitHub abre `Settings` → `Pages`.
4. En `Build and deployment`, selecciona `Deploy from a branch`.
5. Selecciona la rama `main` y la carpeta `/(root)`; guarda.
6. GitHub mostrará la dirección pública del sitio en esa misma sección.

Para una cuenta GitHub Free, GitHub Pages está disponible para repositorios públicos. El sitio publicado es público; no subas datos personales, contraseñas ni claves secretas.

## Configuración de Supabase después de publicar

En Supabase abre `Authentication` → `URL Configuration`:

- `Site URL`: reemplázala por la URL pública exacta que GitHub Pages muestre para el repositorio, incluyendo la barra final.
- En `Redirect URLs`, agrega la URL exacta del sitio y el patrón `https://rodolfolpez9803.github.io/guia-fauna-tachira/**` después de confirmar el nombre del repositorio. Para pruebas locales puedes agregar `http://localhost:8000/**`.

Si el nombre del repositorio cambia, también cambia la URL de GitHub Pages y debes actualizar estas direcciones.

## Supabase y seguridad

`js/supabase-config.js` contiene la URL del proyecto y una clave `sb_publishable_`, diseñada para uso público en el navegador. La seguridad de los datos depende de las políticas RLS instaladas en Supabase.

**Nunca agregues al repositorio una clave `sb_secret_`, una clave `service_role`, la contraseña de PostgreSQL ni archivos `.env` con secretos.** El archivo `.gitignore` excluye variables locales comunes, pero revisa siempre los cambios antes de hacer un commit.

Las cuentas de integrantes se crean mediante invitación del administrador desde Supabase Authentication. La aplicación no ofrece registro público.

## Alcance del registro de observaciones

Las observaciones se almacenan en Supabase para que los integrantes autenticados puedan compartirlas. Evita registrar direcciones exactas, coordenadas de viviendas o datos personales de terceros. Las fotografías se gestionan en el bucket privado configurado en Supabase; la carga de fotografías desde el formulario puede requerir una etapa adicional de desarrollo.

## Documentación adicional

Consulta `LEEME.txt`, `supabase/README.md` y `supabase/INTEGRACION_WEB.md` antes de modificar el esquema o las políticas. La migración inicial ya fue ejecutada en la instancia del equipo; no la vuelvas a ejecutar como parte del despliegue del sitio.
