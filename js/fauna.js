// Busca y filtra las tarjetas; cada animal conduce a un HTML independiente.
document.addEventListener('DOMContentLoaded', () => {
  const animals = window.FAUNA_ANIMALS || [];
  const cards = document.getElementById('animalCards');
  const searchInput = document.getElementById('searchInput');
  const habitatSelect = document.getElementById('habitatSelect');
  const emptyState = document.getElementById('emptyState');
  if (!cards || !searchInput || !habitatSelect) return;
  let activeFilter = 'todos';
  const habitatNames = {casa:'Casa', patio:'Patios y jardines', alrededores:'Alrededores'};
  const esc = value => String(value ?? '').replace(/[&<>"']/g, ch => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[ch]));
  function renderCards() {
    const query = searchInput.value.trim().toLocaleLowerCase('es');
    const filter = habitatSelect.value !== 'todos' ? habitatSelect.value : activeFilter;
    const filtered = animals.filter(a => {
      const text = `${a.name} ${a.place} ${a.role} ${a.regionalEvidence || ''}`.toLocaleLowerCase('es');
      return (!query || text.includes(query)) && (filter === 'todos' || a.habitat === filter);
    });
    cards.innerHTML = filtered.map(a => `<a class="animal-card" href="../fichas/${encodeURIComponent(a.id)}.html"><img class="animal-card-image" src="../assets/${encodeURIComponent(a.image)}" alt="${esc(a.imageAlt)}" loading="lazy"><div class="animal-card-content"><div class="card-top"><div class="animal-icon" aria-hidden="true">${a.icon}</div><span class="habitat-tag">${esc(habitatNames[a.habitat] || 'Fauna')}</span></div><h3>${esc(a.name)}</h3><p>${esc(a.role)}</p><div class="card-bottom"><span>Ver ficha completa</span><span>↗</span></div></div></a>`).join('');
    emptyState.style.display = filtered.length ? 'none' : 'block';
  }
  searchInput.addEventListener('input', renderCards);
  habitatSelect.addEventListener('change', () => {
    activeFilter = 'todos';
    document.querySelectorAll('.chip').forEach(c => c.classList.toggle('active', c.dataset.filter === 'todos'));
    renderCards();
  });
  document.querySelectorAll('.chip').forEach(chip => chip.addEventListener('click', () => {
    activeFilter = chip.dataset.filter;
    habitatSelect.value = 'todos';
    document.querySelectorAll('.chip').forEach(c => c.classList.toggle('active', c === chip));
    renderCards();
  }));
  renderCards();
});
