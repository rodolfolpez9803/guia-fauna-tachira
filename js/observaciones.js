/*
 * Registro compartido de observaciones con Supabase.
 * Mantiene la exportación CSV/JSON y permite importar respaldos locales antiguos.
 * No ofrece registro público: las cuentas del equipo las invita el administrador.
 */
document.addEventListener('DOMContentLoaded', () => {
  const client = window.faunaSupabase;
  const el = id => document.getElementById(id);
  const connectionStatus = el('connectionStatus');
  const loginPanel = el('authPanel');
  const loginForm = el('teamLoginForm');
  const loginStatus = el('loginStatus');
  const workspace = el('cloudWorkspace');
  const observationForm = el('observationForm');
  const obsStatus = el('obsStatus');
  const obsDate = el('obsDate');
  const obsRows = el('observationRows');
  const obsTableWrap = el('observationTableWrap');
  const OBS_KEY = 'fauna_tachira_observations_v1';

  if (!client) {
    setConnection('error', window.faunaSupabaseError || 'No se pudo iniciar la conexión con Supabase.');
    loginStatus.textContent = 'Comprueba que el archivo de configuración esté cargado y que tengas conexión a Internet.';
    loginStatus.dataset.kind = 'error';
    loginForm.querySelector('button[type="submit"]').disabled = true;
    return;
  }

  let currentUser = null;
  let currentProfile = null;
  let groupRows = [];
  let groupBySlug = new Map();
  let groupById = new Map();
  let memberNames = new Map();
  let remoteObservations = [];
  let isLoading = false;

  const groupLabelToSlug = new Map([
    ['no identificado', 'no_identificado'],
    ['no identificado / no estoy seguro', 'no_identificado'],
    ['no_identificado', 'no_identificado'],
    ['lagartijas', 'lagartijas'],
    ['aranas', 'aranas'],
    ['anfibios', 'anfibios'],
    ['alacranes', 'alacranes'],
    ['zarigueyas', 'zarigueyas'],
    ['murcielagos', 'murcielagos'],
    ['serpientes', 'serpientes'],
    ['polinizadores', 'polinizadores'],
    ['aves', 'aves'],
    ['tuqueque u otra lagartija', 'lagartijas'],
    ['araña', 'aranas'],
    ['sapo o rana', 'anfibios'],
    ['alacrán o escorpión', 'alacranes'],
    ['rabipelado o zarigüeya', 'zarigueyas'],
    ['murciélago', 'murcielagos'],
    ['serpiente o culebra', 'serpientes'],
    ['abeja, avispa o mariposa', 'polinizadores'],
    ['ave', 'aves'],
    ['otro animal', 'no_identificado'],
    ['tuqueques y otras lagartijas', 'lagartijas'],
    ['arañas', 'aranas'],
    ['sapos, ranas y salamandras', 'anfibios'],
    ['alacranes o escorpiones', 'alacranes'],
    ['rabipelados o zarigueyas', 'zarigueyas'],
    ['murcielagos', 'murcielagos'],
    ['murciélagos', 'murcielagos'],
    ['serpientes y culebras', 'serpientes'],
    ['abejas, avispas y mariposas', 'polinizadores'],
    ['aves pequeñas y aves de jardín', 'aves'],
    ['animal no identificado', 'no_identificado']
  ]);
  const habitatMap = new Map([
    ['vivienda', 'vivienda_interior'], ['vivienda (interior)', 'vivienda_interior'], ['vivienda_interior', 'vivienda_interior'],
    ['patio o jardín', 'patio_jardin'], ['patio o jardin', 'patio_jardin'], ['patio_jardin', 'patio_jardin'],
    ['calle o zona urbana', 'calle_urbana'], ['calle_urbana', 'calle_urbana'],
    ['zona verde o quebrada', 'zona_verde_quebrada'], ['zona_verde_quebrada', 'zona_verde_quebrada'],
    ['área rural o agrícola', 'area_rural_agricola'], ['area rural o agricola', 'area_rural_agricola'], ['area_rural_agricola', 'area_rural_agricola'],
    ['otro', 'otro']
  ]);
  const behaviorMap = new Map([
    ['solo estaba presente', 'presente'], ['presente', 'presente'],
    ['alimentándose', 'alimentandose'], ['alimentandose', 'alimentandose'],
    ['en reposo o refugio', 'reposo_refugio'], ['reposo o refugio', 'reposo_refugio'], ['reposo_refugio', 'reposo_refugio'],
    ['desplazándose', 'desplazandose'], ['desplazandose', 'desplazandose'],
    ['en un nido o colonia', 'nido_colonia'], ['nido o colonia', 'nido_colonia'], ['nido_colonia', 'nido_colonia'],
    ['no se pudo determinar', 'no_determinado'], ['no_determinado', 'no_determinado'],
    ['otro', 'otro']
  ]);
  const evidenceMap = new Map([
    ['observación directa', 'observacion_directa'], ['observacion directa', 'observacion_directa'], ['observacion_directa', 'observacion_directa'],
    ['fotografía tomada a distancia', 'fotografia'], ['fotografia tomada a distancia', 'fotografia'], ['fotografía', 'fotografia'], ['fotografia', 'fotografia'],
    ['audio o canto', 'audio_canto'], ['audio_canto', 'audio_canto'],
    ['rastro o señal indirecta', 'rastro_indirecto'], ['rastro_indirecto', 'rastro_indirecto'],
    ['registro de otra persona (por verificar)', 'tercero_por_verificar'], ['tercero_por_verificar', 'tercero_por_verificar']
  ]);
  const identificationMap = new Map([
    ['solo grupo animal', 'grupo'], ['grupo', 'grupo'],
    ['nombre común tentativo', 'nombre_comun_tentativo'], ['nombre comun tentativo', 'nombre_comun_tentativo'], ['nombre_comun_tentativo', 'nombre_comun_tentativo'],
    ['identificación contrastada', 'especie_contrastada'], ['identificacion contrastada', 'especie_contrastada'], ['especie_contrastada', 'especie_contrastada']
  ]);

  function normalize(value) {
    return String(value ?? '').trim().toLocaleLowerCase('es').normalize('NFD').replace(/[\u0300-\u036f]/g, '');
  }
  function escapeHtml(value) {
    return String(value ?? '').replace(/[&<>"']/g, ch => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[ch]));
  }
  function setConnection(state, message) {
    connectionStatus.dataset.state = state;
    connectionStatus.querySelector('.connection-text').textContent = message;
  }
  function setLoginMessage(message, kind = '') {
    loginStatus.textContent = message;
    loginStatus.dataset.kind = kind;
    loginStatus.hidden = !message;
  }
  function setObservationMessage(message, kind = '') {
    obsStatus.textContent = message;
    obsStatus.dataset.kind = kind;
    obsStatus.style.display = message ? 'block' : 'none';
  }
  function setBusy(button, busy, textWhenBusy = 'Procesando…') {
    if (!button) return;
    if (busy) {
      button.dataset.originalText = button.textContent;
      button.textContent = textWhenBusy;
      button.disabled = true;
    } else {
      button.textContent = button.dataset.originalText || button.textContent;
      button.disabled = false;
    }
  }
  function localDateValue() {
    const d = new Date();
    return `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`;
  }
  function mapValue(map, value, fallback) {
    const key = normalize(value);
    return map.get(key) || fallback;
  }
  function groupSlugFromLabel(label) {
    return groupLabelToSlug.get(normalize(label)) || 'no_identificado';
  }
  function habitatLabel(code) {
    return ({vivienda_interior:'Vivienda (interior)',patio_jardin:'Patio o jardín',calle_urbana:'Calle o zona urbana',zona_verde_quebrada:'Zona verde o quebrada',area_rural_agricola:'Área rural o agrícola',otro:'Otro'})[code] || code || 'No registrado';
  }
  function behaviorLabel(code) {
    return ({presente:'Solo estaba presente',alimentandose:'Alimentándose',reposo_refugio:'En reposo o refugio',desplazandose:'Desplazándose',nido_colonia:'En un nido o colonia',no_determinado:'No se pudo determinar',otro:'Otro'})[code] || code || 'No registrado';
  }
  function evidenceLabel(code) {
    return ({observacion_directa:'Observación directa',fotografia:'Fotografía tomada a distancia',audio_canto:'Audio o canto',rastro_indirecto:'Rastro o señal indirecta',tercero_por_verificar:'Registro de otra persona (por verificar)'})[code] || code || 'No registrado';
  }
  function identificationLabel(code) {
    return ({grupo:'Solo grupo animal',nombre_comun_tentativo:'Nombre común tentativo',especie_contrastada:'Identificación contrastada'})[code] || code || 'Sin dato';
  }
  function reviewLabel(status) {
    return ({pendiente:'Pendiente de revisión',aprobada:'Aprobada',requiere_correccion:'Requiere corrección',rechazada:'Rechazada'})[status] || status;
  }
  function statusClass(status) {
    return ({pendiente:'pending',aprobada:'approved',requiere_correccion:'correction',rechazada:'rejected'})[status] || '';
  }

  async function testPublicConnection() {
    setConnection('loading', 'Comprobando conexión con la base de datos…');
    const { error } = await client.from('fauna_groups').select('id').limit(1);
    if (error) {
      console.error('Supabase public connection:', error);
      const extra = error.code === 'PGRST205' || error.code === 'PGRST106'
        ? ' Comprueba que el esquema public esté habilitado en la configuración de Data API.'
        : '';
      setConnection('error', `No se pudo consultar el catálogo: ${error.message}.${extra}`);
      return false;
    }
    setConnection('ok', 'Conexión con Supabase establecida. El catálogo público responde correctamente.');
    return true;
  }

  function showLoggedOut() {
    currentUser = null;
    currentProfile = null;
    remoteObservations = [];
    loginPanel.hidden = false;
    workspace.hidden = true;
    el('accountBar').hidden = true;
    setLoginMessage('Inicia sesión con la cuenta que te haya invitado el administrador del equipo. No hay registro público.', '');
  }

  async function loadProfile(user) {
    const { data, error } = await client
      .from('profiles')
      .select('id, display_name, role, is_active')
      .eq('id', user.id)
      .maybeSingle();
    if (error) throw error;
    if (!data) throw new Error('No encontramos un perfil activo para esta cuenta. Pide al administrador que compruebe la invitación y el perfil en Supabase.');
    if (!data.is_active) throw new Error('Tu cuenta está desactivada. Contacta al administrador del equipo.');
    if (!['admin','member'].includes(data.role)) throw new Error('El rol de esta cuenta no es válido. Contacta al administrador.');
    return data;
  }

  async function applySession(session) {
    if (!session?.user) {
      showLoggedOut();
      return;
    }
    try {
      currentUser = session.user;
      currentProfile = await loadProfile(session.user);
      el('teamUserName').textContent = currentProfile.display_name || session.user.email;
      el('teamUserEmail').textContent = session.user.email || '';
      el('teamRoleBadge').textContent = currentProfile.role === 'admin' ? 'Administrador' : 'Integrante';
      el('accountBar').hidden = false;
      loginPanel.hidden = true;
      workspace.hidden = false;
      setObservationMessage('Sesión iniciada. Cargando las observaciones compartidas del equipo…');
      await loadWorkspace();
    } catch (error) {
      console.error('No se pudo validar el perfil:', error);
      loginPanel.hidden = false;
      workspace.hidden = true;
      el('accountBar').hidden = true;
      setLoginMessage(error.message || 'No se pudo validar el perfil del equipo.', 'error');
    }
  }

  async function loadWorkspace() {
    if (isLoading) return;
    isLoading = true;
    try {
      const [groupsResult, observationsResult, profilesResult] = await Promise.all([
        client.from('fauna_groups').select('id,slug,name,icon,display_order').order('display_order'),
        client.from('observations').select('id,observed_on,group_id,species_id,tentative_name,locality_label,municipality,parish,habitat,count_estimate,behavior,evidence_type,identification_level,notes,review_status,review_notes,submitted_by,reviewed_by,reviewed_at,created_at').order('observed_on', {ascending:false}).order('created_at', {ascending:false}).limit(1000),
        client.from('profiles').select('id,display_name')
      ]);
      if (groupsResult.error) throw groupsResult.error;
      if (observationsResult.error) throw observationsResult.error;
      groupRows = groupsResult.data || [];
      groupBySlug = new Map(groupRows.map(g => [g.slug, g]));
      groupById = new Map(groupRows.map(g => [g.id, g]));
      memberNames = new Map((profilesResult.data || []).map(p => [p.id, p.display_name]));
      remoteObservations = observationsResult.data || [];
      renderObservations();
      setObservationMessage(`Se cargaron ${remoteObservations.length} observaciones compartidas. Los datos proceden de Supabase.`, 'success');
    } catch (error) {
      console.error('Error al cargar observaciones:', error);
      setObservationMessage(`No se pudieron cargar los registros: ${error.message}. Revisa la conexión, las políticas RLS y que el usuario tenga un perfil activo.`, 'error');
    } finally {
      isLoading = false;
    }
  }

  function renderBars(values, targetId) {
    const target = el(targetId);
    const entries = Object.entries(values).sort((a,b) => b[1]-a[1]);
    const max = Math.max(1, ...entries.map(item => item[1]));
    target.innerHTML = entries.map(([label,count]) => `<div class="stat-row"><span>${escapeHtml(label)}</span><div class="stat-track"><div class="stat-fill" style="width:${Math.max(3,count/max*100)}%"></div></div><span class="stat-count">${count}</span></div>`).join('') || '<p class="cloud-note">Aún no hay datos.</p>';
  }

  function renderObservations() {
    const items = remoteObservations;
    el('obsCountLabel').textContent = String(items.length);
    obsTableWrap.hidden = items.length === 0;
    el('obsCharts').hidden = items.length === 0;
    const countBy = (getter, labelGetter = x => x) => items.reduce((acc,item) => {
      const label = labelGetter(getter(item)) || 'No registrado';
      acc[label] = (acc[label] || 0) + 1;
      return acc;
    }, {});
    renderBars(countBy(row => groupById.get(row.group_id)?.name || 'Grupo no disponible'), 'obsGroupStats');
    renderBars(countBy(row => habitatLabel(row.habitat)), 'obsHabitatStats');
    renderBars(countBy(row => identificationLabel(row.identification_level)), 'obsIdStats');

    if (!items.length) {
      obsRows.innerHTML = '<tr><td colspan="8"><div class="cloud-empty">El equipo todavía no ha registrado observaciones.</div></td></tr>';
      return;
    }
    obsRows.innerHTML = items.map(row => {
      const group = groupById.get(row.group_id);
      const ownerName = memberNames.get(row.submitted_by) || 'Integrante';
      const canDelete = currentProfile.role === 'admin' || (row.submitted_by === currentUser.id && row.review_status === 'pendiente');
      const reviewActions = currentProfile.role === 'admin' && row.review_status !== 'aprobada'
        ? `<div class="cloud-record-actions"><button type="button" data-review="aprobada" data-id="${escapeHtml(row.id)}">Aprobar</button><button type="button" data-review="requiere_correccion" data-id="${escapeHtml(row.id)}">Solicitar corrección</button><button type="button" class="danger" data-review="rechazada" data-id="${escapeHtml(row.id)}">Rechazar</button></div>` : '';
      const deleteAction = canDelete ? `<button type="button" class="danger" data-delete="${escapeHtml(row.id)}">Eliminar</button>` : '';
      const notes = row.review_notes ? `<div class="cloud-review-note">Nota: ${escapeHtml(row.review_notes)}</div>` : '';
      return `<tr>
        <td>${escapeHtml(row.observed_on)}</td>
        <td>${escapeHtml(group?.name || 'Grupo no disponible')}${row.tentative_name ? `<br><small>${escapeHtml(row.tentative_name)}</small>` : ''}</td>
        <td>${escapeHtml(row.locality_label)}${row.municipality ? `<br><small>${escapeHtml(row.municipality)}</small>` : ''}</td>
        <td>${escapeHtml(habitatLabel(row.habitat))}</td>
        <td>${escapeHtml(evidenceLabel(row.evidence_type))}</td>
        <td>${escapeHtml(identificationLabel(row.identification_level))}</td>
        <td>${escapeHtml(row.count_estimate)}</td>
        <td><span class="review-pill ${statusClass(row.review_status)}">${escapeHtml(reviewLabel(row.review_status))}</span><br><small>${escapeHtml(ownerName)}</small>${notes}<div class="cloud-record-actions">${reviewActions}${deleteAction}</div></td>
      </tr>`;
    }).join('');

    obsRows.querySelectorAll('[data-delete]').forEach(button => button.addEventListener('click', () => deleteObservation(button.dataset.delete, button)));
    obsRows.querySelectorAll('[data-review]').forEach(button => button.addEventListener('click', () => reviewObservation(button.dataset.id, button.dataset.review, button)));
  }

  async function deleteObservation(id, button) {
    if (!confirm('¿Eliminar esta observación compartida? Esta acción no se puede deshacer.')) return;
    setBusy(button, true, 'Eliminando…');
    const { error } = await client.from('observations').delete().eq('id', id);
    if (error) {
      setBusy(button, false);
      setObservationMessage(`No se pudo eliminar el registro: ${error.message}`, 'error');
      return;
    }
    remoteObservations = remoteObservations.filter(row => row.id !== id);
    renderObservations();
    setObservationMessage('La observación se eliminó de la base de datos compartida.', 'success');
  }

  async function reviewObservation(id, status, button) {
    const promptText = status === 'aprobada'
      ? 'Nota de revisión (opcional):'
      : status === 'rechazada' ? 'Motivo del rechazo (recomendado):' : 'Indica qué debe corregirse:';
    const note = prompt(promptText, '');
    if (note === null) return;
    setBusy(button, true, 'Guardando…');
    const { error } = await client.rpc('review_observation', {
      p_observation_id: id,
      p_status: status,
      p_review_notes: note.trim() || null
    });
    if (error) {
      setBusy(button, false);
      setObservationMessage(`No se pudo actualizar la revisión: ${error.message}`, 'error');
      return;
    }
    await loadWorkspace();
    setObservationMessage(`La observación ahora figura como «${reviewLabel(status)}».`, 'success');
  }

  async function submitObservation(event) {
    event.preventDefault();
    if (!currentUser || !currentProfile?.is_active) {
      setObservationMessage('Inicia sesión con una cuenta activa del equipo para registrar observaciones.', 'error');
      return;
    }
    const button = observationForm.querySelector('button[type="submit"]');
    const groupSlug = groupSlugFromLabel(el('obsGroup').value);
    const group = groupBySlug.get(groupSlug);
    if (!group) {
      setObservationMessage('No se encontró el grupo animal en el catálogo de Supabase. Actualiza la página y vuelve a intentarlo.', 'error');
      return;
    }
    const date = el('obsDate').value;
    const locality = el('obsPlace').value.trim();
    const count = Number(el('obsCount').value);
    if (!date || !locality || locality.length < 2 || !Number.isInteger(count) || count < 1 || count > 999) {
      setObservationMessage('Revisa la fecha, la localidad general y la cantidad antes de guardar.', 'error');
      return;
    }
    const payload = {
      observed_on: date,
      group_id: group.id,
      tentative_name: el('obsTentativeName').value.trim() || null,
      locality_label: locality,
      habitat: mapValue(habitatMap, el('obsHabitat').value, 'otro'),
      count_estimate: count,
      behavior: mapValue(behaviorMap, el('obsBehavior').value, 'no_determinado'),
      evidence_type: mapValue(evidenceMap, el('obsEvidence').value, 'observacion_directa'),
      identification_level: mapValue(identificationMap, el('obsIdLevel').value, 'grupo'),
      notes: el('obsNotes').value.trim() || null
      // submitted_by y review_status se asignan en PostgreSQL mediante auth.uid() y DEFAULT.
    };
    setBusy(button, true, 'Guardando…');
    const { error } = await client.from('observations').insert(payload);
    setBusy(button, false);
    if (error) {
      console.error('Insert observation:', error);
      setObservationMessage(`No se pudo guardar la observación: ${error.message}. Comprueba que tu perfil esté activo y que la sesión siga vigente.`, 'error');
      return;
    }
    observationForm.reset();
    obsDate.value = localDateValue();
    el('obsGroup').value = 'No identificado';
    el('obsCount').value = '1';
    el('obsIdLevel').value = 'Solo grupo animal';
    await loadWorkspace();
    setObservationMessage('¡Observación guardada en Supabase! Ya está disponible para los demás integrantes del equipo.', 'success');
  }

  function downloadFile(filename, content, type) {
    const blob = new Blob([content], {type});
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = filename;
    document.body.appendChild(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  }

  function rowsForExport() {
    return remoteObservations.map(row => ({
      id: row.id,
      date: row.observed_on,
      group: groupById.get(row.group_id)?.name || 'Grupo no disponible',
      place: row.locality_label,
      municipality: row.municipality || '',
      habitat: habitatLabel(row.habitat),
      count: row.count_estimate,
      behavior: behaviorLabel(row.behavior),
      evidence: evidenceLabel(row.evidence_type),
      idLevel: identificationLabel(row.identification_level),
      tentativeName: row.tentative_name || '',
      notes: row.notes || '',
      reviewStatus: reviewLabel(row.review_status),
      submittedBy: memberNames.get(row.submitted_by) || 'Integrante'
    }));
  }

  function exportCsv() {
    const rows = rowsForExport();
    if (!rows.length) return setObservationMessage('Todavía no hay observaciones compartidas para exportar.', 'error');
    const columns = ['ID','Fecha','Grupo','Localidad general','Municipio','Ambiente','Cantidad aproximada','Comportamiento','Tipo de evidencia','Nivel de identificación','Nombre tentativo','Descripción','Estado de revisión','Integrante'];
    const data = rows.map(o => [o.id,o.date,o.group,o.place,o.municipality,o.habitat,o.count,o.behavior,o.evidence,o.idLevel,o.tentativeName,o.notes,o.reviewStatus,o.submittedBy]);
    const quote = value => `"${String(value ?? '').replace(/"/g,'""')}"`;
    const csv = '\ufeff' + [columns,...data].map(row => row.map(quote).join(';')).join('\r\n');
    downloadFile('observaciones_compartidas_fauna_tachira.csv', csv, 'text/csv;charset=utf-8;');
    setObservationMessage(`Se exportaron ${rows.length} observaciones compartidas a CSV.`, 'success');
  }

  function exportJson() {
    const rows = rowsForExport();
    if (!rows.length) return setObservationMessage('Todavía no hay observaciones compartidas para respaldar.', 'error');
    const backup = {schemaVersion:2, app:'Fauna cercana · Táchira', source:'Supabase', exportedAt:new Date().toISOString(), observations:rows};
    downloadFile('respaldo_observaciones_supabase_fauna_tachira.json', JSON.stringify(backup,null,2), 'application/json;charset=utf-8');
    setObservationMessage(`Se exportó un respaldo JSON con ${rows.length} observaciones.`, 'success');
  }

  function legacyToPayload(item) {
    const date = String(item.date || item.observed_on || '');
    const place = String(item.place || item.locality_label || '').trim().slice(0,90);
    const count = Number(item.count ?? item.count_estimate ?? 1);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date) || place.length < 2 || !Number.isInteger(count) || count < 1 || count > 999) return null;
    const slug = groupSlugFromLabel(item.group || item.group_slug || 'No identificado');
    const group = groupBySlug.get(slug);
    if (!group) return null;
    return {
      observed_on: date,
      group_id: group.id,
      tentative_name: String(item.tentativeName || item.tentative_name || '').trim().slice(0,160) || null,
      locality_label: place,
      habitat: mapValue(habitatMap, item.habitat, 'otro'),
      count_estimate: count,
      behavior: mapValue(behaviorMap, item.behavior, 'no_determinado'),
      evidence_type: mapValue(evidenceMap, item.evidence, 'observacion_directa'),
      identification_level: mapValue(identificationMap, item.idLevel || item.identification_level, 'grupo'),
      notes: String(item.notes || '').trim().slice(0,1500) || null
    };
  }

  function fingerprint(row) {
    return [row.observed_on,row.group_id,normalize(row.locality_label),row.habitat,row.count_estimate,row.behavior,row.evidence_type,row.identification_level,normalize(row.notes)].join('|');
  }

  async function importRecords(incoming, sourceName) {
    if (!Array.isArray(incoming) || !incoming.length) throw new Error('El archivo no contiene observaciones.');
    if (incoming.length > 5000) throw new Error('El archivo contiene demasiados registros (máximo 5000).');
    const existing = new Set(remoteObservations.map(fingerprint));
    const payloads = [];
    for (const raw of incoming) {
      if (!raw || typeof raw !== 'object') continue;
      const payload = legacyToPayload(raw);
      if (!payload) continue;
      const key = fingerprint(payload);
      if (existing.has(key)) continue;
      existing.add(key);
      payloads.push(payload);
    }
    if (!payloads.length) throw new Error('No se encontraron registros válidos nuevos. Los registros duplicados o incompletos fueron omitidos.');
    const { error } = await client.from('observations').insert(payloads);
    if (error) throw error;
    await loadWorkspace();
    setObservationMessage(`Se importaron ${payloads.length} registros desde ${sourceName}. Todos quedaron pendientes de revisión.`, 'success');
  }

  async function importJsonFile(event) {
    const file = event.target.files?.[0];
    if (!file) return;
    try {
      if (file.size > 5 * 1024 * 1024) throw new Error('El archivo supera el límite de 5 MB.');
      const raw = JSON.parse(await file.text());
      const incoming = Array.isArray(raw) ? raw : raw?.observations;
      await importRecords(incoming, file.name);
    } catch (error) {
      setObservationMessage(`No se pudo importar el respaldo: ${error.message}`, 'error');
    } finally {
      event.target.value = '';
    }
  }

  async function importLocalStorage() {
    let incoming;
    try { incoming = JSON.parse(localStorage.getItem(OBS_KEY) || '[]'); }
    catch { return setObservationMessage('No se pudo leer el registro local antiguo de este navegador.', 'error'); }
    if (!Array.isArray(incoming) || !incoming.length) return setObservationMessage('Este navegador no contiene registros locales antiguos para transferir.', 'error');
    if (!confirm(`Se encontraron ${incoming.length} registros locales. Se intentarán transferir a Supabase como observaciones pendientes. ¿Continuar?`)) return;
    try { await importRecords(incoming, 'el almacenamiento local de este navegador'); }
    catch (error) { setObservationMessage(`No se pudieron transferir los registros locales: ${error.message}`, 'error'); }
  }

  async function signIn(event) {
    event.preventDefault();
    const button = loginForm.querySelector('button[type="submit"]');
    const email = el('teamEmail').value.trim();
    const password = el('teamPassword').value;
    if (!email || !password) return setLoginMessage('Introduce tu correo y contraseña.', 'error');
    setBusy(button, true, 'Iniciando sesión…');
    const { data, error } = await client.auth.signInWithPassword({email, password});
    setBusy(button, false);
    if (error) {
      console.error('Supabase sign-in:', error);
      setLoginMessage('No se pudo iniciar sesión. Verifica el correo, la contraseña y que hayas aceptado la invitación.', 'error');
      return;
    }
    el('teamPassword').value = '';
    setLoginMessage('Acceso correcto. Cargando tu perfil…', 'success');
    await applySession(data.session);
  }

  async function signOut() {
    const { error } = await client.auth.signOut({scope:'local'});
    if (error) {
      setObservationMessage(`No se pudo cerrar la sesión: ${error.message}`, 'error');
      return;
    }
    showLoggedOut();
    setLoginMessage('La sesión se cerró correctamente.', 'success');
  }

  // Eventos de la interfaz.
  obsDate.value = localDateValue();
  loginForm.addEventListener('submit', signIn);
  el('signOutButton').addEventListener('click', signOut);
  observationForm.addEventListener('submit', submitObservation);
  el('exportObservations').addEventListener('click', exportCsv);
  el('exportObservationsJson').addEventListener('click', exportJson);
  el('importObservationsFile').addEventListener('change', importJsonFile);
  el('importLegacyLocal').addEventListener('click', importLocalStorage);
  el('refreshObservations').addEventListener('click', loadWorkspace);

  // El evento de Auth puede dispararse durante la inicialización; no se espera
  // una consulta dentro del callback para evitar bloquear el cliente de Auth.
  client.auth.onAuthStateChange((event, session) => {
    if (['INITIAL_SESSION','SIGNED_IN','SIGNED_OUT','USER_UPDATED','PASSWORD_RECOVERY'].includes(event)) {
      Promise.resolve().then(() => applySession(session));
    }
  });
  testPublicConnection();
  client.auth.getSession().then(({data,error}) => {
    if (error) setLoginMessage(`No se pudo recuperar la sesión: ${error.message}`, 'error');
    else applySession(data.session);
  });
});
