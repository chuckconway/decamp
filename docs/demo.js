// The working picture at the top of the page. Everything starts where a Mac would leave it.
{
  const tile = (fill, mark) => `<svg viewBox="0 0 40 40" aria-hidden="true"><rect width="40" height="40" rx="10" fill="${fill}"/><g fill="none" stroke="#fff" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round">${mark}</g></svg>`;
  const names = ['Left', 'Right'];
  // Position and size are shares of a monitor, listed back to front.
  const apps = [
    { name: 'Calendar', at: 0, box: [.05, .23, .55, .53], icon: tile('#d8473a', '<rect x="10" y="11" width="20" height="19" rx="3"/><path d="M10 17h20M16 8v5M24 8v5"/>') },
    { name: 'Mail', at: 0, box: [.42, .28, .53, .58], icon: tile('#2f76dd', '<rect x="9" y="12" width="22" height="16" rx="3"/><path d="m10 14 10 8 10-8"/>') },
    { name: 'Notes', at: 0, box: [.14, .5, .38, .42], icon: tile('#b07a08', '<path d="M12 13h16M12 20h16M12 27h9"/>') },
    { name: 'Music', at: 1, box: [.52, .4, .42, .5], icon: tile('#7a4fd0', '<path d="M16 27V13l12-2v13"/><circle cx="13.500" cy="27" r="2.500"/><circle cx="25.500" cy="24" r="2.500"/>') },
  ];
  const $ = (id) => document.getElementById(id);
  const plural = (n) => (n === 1 ? '1 window' : `${n} windows`);
  const history = [];

  // Where a monitor's glass sits in the stage, in percent.
  const glass = [{ x: .8, w: 45.4 }, { x: 53.800, w: 45.4 }];
  const layer = $('windows');
  for (const app of apps) {
    app.el = document.createElement('div');
    app.el.className = 'win';
    app.el.innerHTML = app.icon;
    layer.append(app.el);
  }

  const point = (from, name) => {
    for (const app of apps) app.el.classList.toggle('dim', !!name && !(app.at === from && app.name === name));
  };

  const draw = () => {
    for (const app of apps) {
      const [x, y, w, h] = app.box, g = glass[app.at];
      Object.assign(app.el.style, {
        left: `${g.x + x * g.w}%`, top: `${2.4 + y * 81.6}%`, width: `${w * g.w}%`, height: `${h * 81.6}%`,
      });
      app.el.classList.toggle('lost', app.at === 0);
      app.el.classList.remove('dim');
    }
    for (const i of [0, 1]) {
      const here = apps.filter((a) => a.at === i);
      $(`count${i}`).textContent = !here.length ? 'Clear' : i ? plural(here.length) : plural(here.length).replace(' ', ' hidden ');
      $(`tray${i}`).replaceChildren(...here.map((app) => {
        const b = document.createElement('button');
        b.innerHTML = app.icon;
        b.setAttribute('aria-label', `Move ${app.name} to ${names[1 - i]}`);
        b.title = app.name;
        b.onclick = () => move([app], i, `${app.name} moved to ${names[1 - i]}`);
        b.onpointerenter = () => point(i, app.name);
        b.onpointerleave = () => point();
        return b;
      }));
    }
    $('back').hidden = !history.length;
  };

  const move = (list, from, message) => {
    if (list.length) {
      history.push(list);
      for (const app of list) app.at = 1 - from;
    }
    $('say').textContent = message;
    draw();
  };

  for (const i of [0, 1]) {
    $(`hit${i}`).onclick = () => {
      const here = apps.filter((a) => a.at === i);
      move(here, i, here.length ? `${plural(here.length)} moved to ${names[1 - i]}` : `${names[i]} is already clear`);
    };
  }
  $('back').onclick = () => {
    const last = history.pop();
    for (const app of last) app.at = 1 - app.at;
    $('say').textContent = `${plural(last.length)} put back`;
    draw();
  };
  draw();
}
