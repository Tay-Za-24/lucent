/* Lucent preview helpers: pixel icons, the pixel crystal, dither bars, keycap feedback. No network, no React. */
(function () {
  // 12x12 pixel icons. '#' = ink. The app draws the same grids (PixelIcon), 2 device px per cell at 24dp.
  var ICONS = {
    home: [
      '............',
      '.....##.....',
      '....#..#....',
      '...#....#...',
      '..#......#..',
      '.#........#.',
      '..#......#..',
      '..#..##..#..',
      '..#..##..#..',
      '..#..##..#..',
      '..########..',
      '............'],
    entries: [
      '............',
      '.##.#######.',
      '............',
      '............',
      '.##.#######.',
      '............',
      '............',
      '.##.#######.',
      '............',
      '............',
      '.##.#####...',
      '............'],
    budgets: [
      '............',
      '.#######....',
      '.#######....',
      '............',
      '.##########.',
      '.##########.',
      '............',
      '.####.......',
      '.####.......',
      '............',
      '.#.#.#.#.#..',
      '............'],
    history: [
      '....####....',
      '..##....##..',
      '.#....#...#.',
      '.#....#...#.',
      '#.....#....#',
      '#.....###..#',
      '#..........#',
      '.#........#.',
      '.#........#.',
      '..##....##..',
      '....####....',
      '............'],
    settings: [
      '............',
      '..##........',
      '############',
      '..##........',
      '............',
      '.......##...',
      '############',
      '.......##...',
      '............',
      '.....##.....',
      '############',
      '.....##.....'],
    eye: [
      '............',
      '............',
      '....####....',
      '..##....##..',
      '.#...##...#.',
      '#...####...#',
      '#...####...#',
      '.#...##...#.',
      '..##....##..',
      '....####....',
      '............',
      '............'],
    'eye-off': [
      '#...........',
      '.#..........',
      '..#.####....',
      '..##....##..',
      '.#..###...#.',
      '#...####...#',
      '#...#####..#',
      '.#...##.#.#.',
      '..##....###.',
      '....####..#.',
      '...........#',
      '............'],
    plus: [
      '............',
      '.....##.....',
      '.....##.....',
      '.....##.....',
      '.....##.....',
      '.##########.',
      '.##########.',
      '.....##.....',
      '.....##.....',
      '.....##.....',
      '.....##.....',
      '............'],
    close: [
      '............',
      '.##......##.',
      '..##....##..',
      '...##..##...',
      '....####....',
      '.....##.....',
      '....####....',
      '...##..##...',
      '..##....##..',
      '.##......##.',
      '............',
      '............'],
    'chevron-left': [
      '............',
      '.......##...',
      '......##....',
      '.....##.....',
      '....##......',
      '...##.......',
      '...##.......',
      '....##......',
      '.....##.....',
      '......##....',
      '.......##...',
      '............'],
    'chevron-right': [
      '............',
      '...##.......',
      '....##......',
      '.....##.....',
      '......##....',
      '.......##...',
      '.......##...',
      '......##....',
      '.....##.....',
      '....##......',
      '...##.......',
      '............']
  };

  // The logo as a 15x17 sprite. 'o' = rim (line-strong), '#' = body (ink-2), '.' = empty, '*' = glint (ink).
  var CRYSTAL = [
    '.......o.......',
    '......o#o......',
    '.....o###o.....',
    '....o#####o....',
    '...o#######o...',
    '..o#########o..',
    '..o#####.###o..',
    '..o####...##o..',
    '..o###.....#o..',
    '..o####...##o..',
    '..o#####.###o..',
    '..o#########o..',
    '...o#######o...',
    '....o#####o....',
    '.....o###o.....',
    '......o#o......',
    '.......o.......'
  ];

  function gridSvg(rows, size, fills) {
    var w = rows[0].length, h = rows.length, out = [];
    for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) {
      var c = rows[y][x];
      if (fills[c]) out.push('<rect x="' + x + '" y="' + y + '" width="1" height="1" class="' + fills[c] + '"/>');
    }
    return '<svg viewBox="0 0 ' + w + ' ' + h + '" width="' + (size * w / Math.max(w, h)) + '" height="' + (size * h / Math.max(w, h)) +
      '" shape-rendering="crispEdges" aria-hidden="true">' + out.join('') + '</svg>';
  }

  function icon(name, size) { return gridSvg(ICONS[name], size || 24, { '#': 'lc-px-ink' }); }
  function crystal(size) { return gridSvg(CRYSTAL, size || 48, { 'o': 'lc-px-rim', '#': 'lc-px-body', '*': 'lc-px-glint' }); }

  // Fills every [data-icon], [data-crystal] and animates .lc-dither[data-value] bars in pixel steps.
  function hydrate(root) {
    root = root || document;
    root.querySelectorAll('[data-icon]').forEach(function (el) { el.innerHTML = icon(el.getAttribute('data-icon'), +el.getAttribute('data-size') || 24); });
    root.querySelectorAll('[data-crystal]').forEach(function (el) { el.innerHTML = crystal(+el.getAttribute('data-crystal') || 48); });
    var still = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    root.querySelectorAll('.lc-dither[data-value]').forEach(function (bar) {
      var v = Math.max(0, +bar.getAttribute('data-value'));
      var fill = bar.querySelector('.lc-dither-fill');
      var pct = Math.min(v, 100);
      bar.classList.toggle('is-caution', v >= 80 && v <= 100);
      bar.classList.toggle('is-over', v > 100);
      bar.classList.toggle('is-zero', v === 0);
      if (!fill) return;
      if (still) { fill.style.width = pct + '%'; return; }
      fill.style.width = '0%';
      requestAnimationFrame(function () { requestAnimationFrame(function () { fill.style.width = pct + '%'; }); });
    });
  }

  // Simulated haptic: a 1-frame shake class on press (the app calls HapticFeedback instead).
  function keycaps(root) {
    (root || document).querySelectorAll('.lc-key').forEach(function (k) {
      k.addEventListener('pointerdown', function () { k.classList.add('is-down'); });
      ['pointerup', 'pointerleave', 'pointercancel'].forEach(function (e) { k.addEventListener(e, function () { k.classList.remove('is-down'); }); });
    });
  }

  window.Lucent = { icons: ICONS, crystalSprite: CRYSTAL, icon: icon, crystal: crystal, hydrate: hydrate, keycaps: keycaps };
  function boot() { hydrate(document); keycaps(document); }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot); else boot();
})();
