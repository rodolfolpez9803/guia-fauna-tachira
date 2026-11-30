/* Inicializa el cliente Supabase compartido por las páginas que lo necesiten. */
(() => {
  const config = window.FAUNA_SUPABASE_CONFIG;
  const sdk = window.supabase;

  if (!config || !config.url || !config.publishableKey) {
    window.faunaSupabaseError = 'Falta la configuración pública de Supabase.';
    return;
  }
  if (!sdk || typeof sdk.createClient !== 'function') {
    window.faunaSupabaseError = 'No se pudo cargar la biblioteca de Supabase. Comprueba la conexión a Internet.';
    return;
  }

  try {
    window.faunaSupabase = sdk.createClient(config.url, config.publishableKey, {
      auth: {
        persistSession: true,
        autoRefreshToken: true,
        detectSessionInUrl: true
      }
    });
  } catch (error) {
    window.faunaSupabaseError = `No se pudo inicializar Supabase: ${error.message}`;
  }
})();
