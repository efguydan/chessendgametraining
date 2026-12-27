// The switch between light and dark, and nothing else. The pages load it in <head>
// without defer, so a remembered choice is there before the first paint.
(() => {
  'use strict';

  const KEY = 'theme';
  // The page's background in styles.css, for the bars of the browser around it.
  const BACKGROUND = { light: '#f2f5fa', dark: '#161c27' };

  const root = document.documentElement;
  const systemDark = matchMedia('(prefers-color-scheme: dark)');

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
    return root.dataset.theme ? root.dataset.theme === 'dark' : systemDark.matches;
  }

  function tellState() {
    document.querySelector('.switch')?.setAttribute('aria-pressed', String(isDark()));
  }

  function show(theme) {
    if (theme) {
      root.dataset.theme = theme;
      for (const meta of document.querySelectorAll('meta[name="theme-color"]')) {
        meta.content = BACKGROUND[theme];
      }
      // Each <source> is a dark screenshot, and follows the system by itself.
      for (const source of document.querySelectorAll('picture source')) {
        source.media = theme === 'dark' ? 'all' : 'not all';
      }
    }
    tellState();
  }

  root.classList.add('js');
  show(remembered());

  // Once more, for what was not there yet.
  document.addEventListener('DOMContentLoaded', () => {
    show(root.dataset.theme);
    document.querySelector('.switch').addEventListener('click', () => {
      const theme = isDark() ? 'light' : 'dark';
      show(theme);
      remember(theme);
    });
  });

  systemDark.addEventListener('change', tellState);

  // The visitor chose on another page: in another tab, or before going back to this one.
  addEventListener('storage', () => show(remembered()));
  addEventListener('pageshow', (event) => {
    if (event.persisted) show(remembered());
  });
})();
