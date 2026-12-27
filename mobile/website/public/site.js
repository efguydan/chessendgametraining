// The switch between light and dark, and nothing else. The pages load it in <head>
// without defer, so a remembered choice is there before the first paint.
(() => {
  'use strict';

  const KEY = 'theme';
  // The page's background in styles.css, for the bars of the browser around it.
  const BACKGROUND = { light: '#f2f5fa', dark: '#161c27' };

  const root = document.documentElement;
  const systemDark = matchMedia('(prefers-color-scheme: dark)');
  const lessMotion = matchMedia('(prefers-reduced-motion: reduce)');

  // The visitor's choice, once there is one. In a fade the page follows a moment later.
  let chosen = null;

  // 'light' or 'dark' if the visitor chose one, and otherwise null: follow the system.
  function remembered() {
    try {
      const theme = localStorage.getItem(KEY);
      return theme in BACKGROUND ? theme : null;
    } catch {
      return null;
    }
  }

  function remember(theme) {
    try {
      localStorage.setItem(KEY, theme);
    } catch {
      // The browser keeps nothing for this site. The choice lasts for this page.
    }
  }

  function isDark() {
    return chosen ? chosen === 'dark' : systemDark.matches;
  }

  function tellState() {
    document.querySelector('.switch')?.setAttribute('aria-pressed', String(isDark()));
  }

  function colourBars(colour) {
    for (const meta of document.querySelectorAll('meta[name="theme-color"]')) {
      meta.content = colour;
    }
  }

  // At once, also when the page was left in the middle of a fade.
  function show(theme) {
    root.classList.remove('fading');
    if (theme) {
      chosen = theme;
      root.dataset.theme = theme;
      colourBars(BACKGROUND[theme]);
      // Each <source> is a dark screenshot, and follows the system by itself.
      for (const source of document.querySelectorAll('picture:only-child source')) {
        source.media = theme === 'dark' ? 'all' : 'not all';
      }
    }
    tellState();
  }

  // Waits until an image can be drawn without an empty moment.
  async function drawable(img) {
    await null; // The browser only now picks another file from a <picture>.
    if (!img.complete) await new Promise((done) => {
      img.onload = img.onerror = done;
      // Safari gives up on it without a word when the visitor leaves the page.
      addEventListener('pageshow', done, { once: true });
    });
    await img.decode().catch(() => {});
  }

  // Lays the dark screenshot over the light one. From then on styles.css shows and hides it.
  async function stack(picture) {
    const [source, light] = picture.children;
    const dark = new Image();
    dark.src = source.srcset;
    dark.alt = '';
    picture.after(dark);
    await drawable(dark);
    source.remove();
    await drawable(light);
    if (dark.naturalWidth && light.naturalWidth) return;
    // One did not load. Back to a single picture, so that the next press asks for it again.
    source.media = isDark() ? 'all' : 'not all';
    picture.prepend(source);
    dark.remove();
  }

  // The colours fade in styles.css. The bars of the browser follow them here.
  function follow() {
    colourBars(getComputedStyle(root).getPropertyValue('--bg'));
    if (root.getAnimations().length) requestAnimationFrame(follow);
    else root.classList.remove('fading');
  }

  // Not a view transition: on iPhone that leaves out the page behind Safari's bars.
  async function fade() {
    const inView = [...document.querySelectorAll('picture:only-child')].filter((picture) => {
      const { top, bottom } = picture.parentNode.getBoundingClientRect();
      return top < innerHeight && bottom > 0 && picture.lastElementChild.complete;
    });
    // On a slow connection the old screenshot stays until the new one is there.
    const limit = new Promise((done) => setTimeout(done, 300));
    await Promise.race([Promise.all(inView.map(stack)), limit]);
    // There already: the visitor pressed again, or left the page and came back.
    if (root.dataset.theme === chosen) return;
    show(chosen);
    root.classList.add('fading');
    follow();
  }

  root.classList.add('js');
  show(remembered());

  // Once more, for what was not there yet.
  document.addEventListener('DOMContentLoaded', () => {
    show(chosen);
    document.querySelector('.switch').addEventListener('click', () => {
      chosen = isDark() ? 'light' : 'dark';
      remember(chosen);
      if (lessMotion.matches) show(chosen);
      else fade();
    });
  });

  systemDark.addEventListener('change', tellState);

  // The visitor chose on another page: in another tab, or before going back to this one.
  addEventListener('storage', () => show(remembered()));
  addEventListener('pageshow', (event) => {
    if (event.persisted) show(remembered());
  });
})();
