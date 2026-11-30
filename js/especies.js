// Búsqueda y filtros de las fichas regionales de especies.
document.addEventListener('DOMContentLoaded', () => {
  const search = document.getElementById('speciesSearch');
  const cards = [...document.querySelectorAll('.documented-species-card')];
  const buttons = [...document.querySelectorAll('[data-filter]')];
  const count = document.getElementById('speciesCount');
  const empty = document.getElementById('speciesEmpty');
  let group = 'todos';
  const normalize = value => (value || '').toLocaleLowerCase('es').normalize('NFD').replace(/[\u0300-\u036f]/g, '');
  const update = () => {
    const query = normalize((search?.value || '').trim());
    let visible = 0;
    cards.forEach(card => {
      const matchesGroup = group === 'todos' || card.dataset.group === group;
      const matchesQuery = !query || normalize(card.dataset.search || '').includes(query);
      const show = matchesGroup && matchesQuery;
      card.hidden = !show;
      if (show) visible += 1;
    });
    if (count) count.textContent = `${visible} ${visible === 1 ? 'ficha encontrada' : 'fichas encontradas'}`;
    if (empty) empty.hidden = visible !== 0;
  };
  search?.addEventListener('input', update);
  buttons.forEach(button => button.addEventListener('click', () => {
    group = button.dataset.filter || 'todos';
    buttons.forEach(item => item.classList.toggle('active', item === button));
    update();
  }));
  update();
});
