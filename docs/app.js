(() => {
  const THEME_KEY = 'reword-site-theme';
  const VALID_THEMES = ['paper', 'matcha', 'dark', 'espresso'];

  function applyTheme(raw) {
    const theme = raw === 'light' ? 'paper' : VALID_THEMES.includes(raw) ? raw : 'paper';
    document.documentElement.dataset.theme = theme;
    try {
      localStorage.setItem(THEME_KEY, theme);
    } catch { /* ignore storage errors */ }

    document.querySelectorAll('[data-set-theme]').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.setTheme === theme);
    });
    document.querySelectorAll('[data-swatch-theme]').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.swatchTheme === theme);
    });
  }

  // Hydrate theme controls
  applyTheme(document.documentElement.dataset.theme || 'paper');
  document.querySelectorAll('[data-set-theme]').forEach((btn) => {
    btn.addEventListener('click', () => applyTheme(btn.dataset.setTheme));
  });
  document.querySelectorAll('[data-swatch-theme]').forEach((btn) => {
    btn.addEventListener('click', () => applyTheme(btn.dataset.swatchTheme));
  });

  // Mobile nav toggle
  const menuBtn = document.querySelector('.menu-toggle');
  const nav = document.getElementById('site-nav');
  if (menuBtn && nav) {
    menuBtn.addEventListener('click', () => {
      const open = nav.classList.toggle('open');
      menuBtn.setAttribute('aria-expanded', String(open));
    });
    nav.querySelectorAll('a').forEach((a) => {
      a.addEventListener('click', () => {
        nav.classList.remove('open');
        menuBtn.setAttribute('aria-expanded', 'false');
      });
    });
  }

  // Reference panel tabs
  document.querySelectorAll('.tab-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      document.querySelectorAll('.tab-btn').forEach((b) => b.classList.remove('active'));
      document.querySelectorAll('.tab-pane').forEach((p) => p.classList.remove('active'));
      btn.classList.add('active');
      const target = document.getElementById(btn.dataset.tab);
      if (target) target.classList.add('active');
    });
  });

  // Interactive Studio Monitor keyboard preview
  const simInput = document.getElementById('simInput');
  const simRadar = document.getElementById('simRadar');
  const simDrawer = document.getElementById('simDrawer');
  let simMode = 'fix';

  function updateRadar(text) {
    if (!simRadar) return;
    const lower = text.toLowerCase();
    if (/whatever|do it your way|fine\.?$/.test(lower.trim())) {
      simRadar.textContent = 'passive tone';
      simRadar.className = 'sim-radar';
    } else if (/delve|kindly|hope this finds you/.test(lower)) {
      simRadar.textContent = 'sounds robotic';
      simRadar.className = 'sim-radar';
    } else {
      simRadar.textContent = 'sounds human';
      simRadar.className = 'sim-radar ok';
    }
  }

  function computeDemoFix(raw) {
    const lower = raw.toLowerCase();
    if (lower.includes('whatever') || lower.includes('do it your way')) {
      return {
        before: 'Sounds good — ',
        diff: "let's go with your approach",
        after: ' and review tomorrow.',
        full: "Sounds good — let's go with your approach and review tomorrow.",
      };
    }
    if (lower.includes('tmrw') || lower.includes('cant make')) {
      return {
        before: "Bro, can't make it ",
        diff: 'tomorrow — stuck with work.',
        after: ' Catch you Sunday?',
        full: "Bro, can't make it tomorrow — stuck with work. Catch you Sunday?",
      };
    }
    const clean = raw.trim();
    const cap = clean ? clean[0].toUpperCase() + clean.slice(1) : 'Type a short draft first.';
    return { before: '', diff: cap, after: '', full: cap };
  }

  function renderSim() {
    if (!simDrawer || !simInput) return;
    const val = simInput.value;
    updateRadar(val);

    document.querySelectorAll('[data-sim]').forEach((b) => {
      b.classList.toggle('active', b.dataset.sim === simMode);
    });

    if (simMode === 'fix') {
      const f = computeDemoFix(val);
      simDrawer.innerHTML = '';
      const line = document.createElement('div');
      line.append(document.createTextNode(f.before));
      const span = document.createElement('span');
      span.className = 'sim-diff';
      span.textContent = f.diff;
      line.append(span, document.createTextNode(f.after));

      const apply = document.createElement('button');
      apply.type = 'button';
      apply.className = 'sim-apply';
      apply.textContent = 'Tap to Replace';
      apply.onclick = () => {
        simInput.value = f.full;
        updateRadar(f.full);
        renderSim();
      };
      simDrawer.append(line, apply);
    } else if (simMode === 'reply') {
      simDrawer.innerHTML = '';
      [
        ['Agree', "Sure — let's include them and keep moving."],
        ['Buy Time', 'Happy to check those after v1 locks this week.'],
        ['Clean No', 'Outside current scope — happy to quote separately.'],
      ].forEach(([label, text]) => {
        const b = document.createElement('button');
        b.type = 'button';
        b.className = 'sim-reply-item';
        b.innerHTML = '<strong></strong> ';
        b.querySelector('strong').textContent = `${label}:`;
        b.append(document.createTextNode(text));
        b.onclick = () => {
          simInput.value = text;
          updateRadar(text);
        };
        simDrawer.append(b);
      });
    } else if (simMode === 'hinglish') {
      simDrawer.innerHTML = '';
      const translated = val.toLowerCase().includes('kal')
        ? "Hey, let's meet tomorrow morning."
        : 'Free hoke batana bhai.';
      const line = document.createElement('div');
      const tag = document.createElement('div');
      tag.style.cssText = 'font-size:0.72rem;color:#a78bfa;font-weight:700;margin-bottom:4px;';
      tag.textContent = val.toLowerCase().includes('kal') ? 'Hinglish → Natural EN' : 'EN → Casual Hinglish';
      const out = document.createElement('div');
      out.textContent = translated;
      line.append(tag, out);

      const apply = document.createElement('button');
      apply.type = 'button';
      apply.className = 'sim-apply';
      apply.textContent = 'Insert Translation';
      apply.onclick = () => {
        simInput.value = translated;
        updateRadar(translated);
      };
      simDrawer.append(line, apply);
    } else if (simMode === 'split') {
      simDrawer.innerHTML = '';
      [
        'Sorry I missed your text earlier!',
        'Was stuck in calls all day.',
        'Free tomorrow to catch up?',
      ].forEach((msg, idx) => {
        const b = document.createElement('button');
        b.type = 'button';
        b.className = 'sim-reply-item';
        b.textContent = `${idx + 1}. ${msg}`;
        b.onclick = () => {
          simInput.value = msg;
          updateRadar(msg);
        };
        simDrawer.append(b);
      });
    }
  }

  document.querySelectorAll('[data-sim]').forEach((btn) => {
    btn.addEventListener('click', () => {
      simMode = btn.dataset.sim;
      renderSim();
    });
  });

  document.querySelectorAll('.dock-tab').forEach((tab) => {
    tab.addEventListener('click', () => {
      document.querySelectorAll('.dock-tab').forEach((t) => t.classList.remove('active'));
      tab.classList.add('active');
      if (simInput) simInput.value = tab.dataset.preset;
      const txt = tab.textContent.toLowerCase();
      simMode = txt.includes('hinglish') ? 'hinglish' : txt.includes('split') ? 'split' : 'fix';
      renderSim();
    });
  });

  document.querySelectorAll('.sim-key').forEach((key) => {
    key.addEventListener('click', () => {
      if (!simInput) return;
      simInput.value += key.dataset.ch || '';
      updateRadar(simInput.value);
    });
  });

  if (simInput) {
    simInput.addEventListener('input', () => updateRadar(simInput.value));
  }
  renderSim();

  // Live GitHub Repo / Release hydration
  fetch('https://api.github.com/repos/theshubzworld/Reword-iOS')
    .then((r) => (r.ok ? r.json() : null))
    .then((repo) => {
      if (!repo) return;
      const starsEl = document.querySelector('[data-repo-stars]');
      if (starsEl && typeof repo.stargazers_count === 'number' && repo.stargazers_count > 0) {
        starsEl.textContent = `${repo.stargazers_count} stars · BYOK`;
      }
    })
    .catch(() => { /* keep static fallback */ });

  fetch('https://api.github.com/repos/theshubzworld/Reword-iOS/releases/latest')
    .then((r) => (r.ok ? r.json() : null))
    .then((rel) => {
      if (!rel || !rel.tag_name) return;
      document.querySelectorAll('[data-latest-version]').forEach((el) => {
        el.textContent = rel.tag_name;
      });
      const statusEl = document.querySelector('[data-release-status]');
      if (statusEl) {
        statusEl.textContent = `Latest release: ${rel.tag_name} · iOS 17+ · Apache 2.0`;
      }
    })
    .catch(() => { /* keep v2.0.0 fallback */ });
})();
