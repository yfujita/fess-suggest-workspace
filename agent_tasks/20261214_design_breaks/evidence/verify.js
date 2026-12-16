async page => {
  const base = 'http://localhost:8080';
  const dir = '/private/tmp/claude-501/s/825749137754/scratchpad/verify/';
  const sleep = ms => new Promise(r => setTimeout(r, ms));
  const browser = page.context().browser();
  const out = {};

  // Every animation frame: what a visitor could see. Also when the loading mark was removed.
  const sampler = () => {
    window.__frames = [];
    const snap = () => {
      const root = document.documentElement;
      const c = document.querySelector('header .navbar > .container');
      const main = document.querySelector('main');
      if (c && main && document.body) {
        const vis = getComputedStyle(main).visibility;
        const s = vis === 'hidden' && getComputedStyle(c).visibility === 'hidden' ? 'hidden'
          : [...document.querySelectorAll('main > section')].filter(e => !e.hidden).map(e => e.id).join(',')
            + '|brand=' + getComputedStyle(document.getElementById('brand-link')).display
            + '|search=' + getComputedStyle(document.getElementById('search-form-wrap')).display
            + '|help=' + document.querySelector('#help-link span').textContent;
        if (window.__frames.at(-1) !== s) window.__frames.push(s);
      }
      if (!window.__shownAt && c && !root.hasAttribute('data-fess-loading')) window.__shownAt = Math.round(performance.now());
      requestAnimationFrame(snap);
    };
    requestAnimationFrame(snap);
  };

  const info = p => p.evaluate(() => {
    const header = document.querySelector('.navbar.fixed-top');
    return {
      loading: document.documentElement.hasAttribute('data-fess-loading'),
      frames: window.__frames, shownAtMs: window.__shownAt,
      focus: document.activeElement && (document.activeElement.id || document.activeElement.tagName),
      headerHeight: header.offsetHeight, paddingTop: document.body.style.paddingTop,
      modal: !!document.querySelector('#login-modal.show'),
      nav: document.getElementById('header-nav').textContent.replace(/\s+/g, ' ').trim(),
    };
  });

  // Each case runs in a fresh context, so nothing comes from a cache.
  async function run(name, { path = '/', viewport = { width: 1280, height: 720 }, scheme = 'light', delay, routes, abort, shots = false, waitMs = 1800, after } = {}) {
    const ctx = await browser.newContext({ viewport, colorScheme: scheme, locale: 'ja-JP' });
    const p = await ctx.newPage();
    const errors = [];
    p.on('console', m => { if (m.type() === 'error') errors.push(m.text().slice(0, 160)); });
    p.on('pageerror', e => errors.push(String(e).slice(0, 160)));
    await p.addInitScript(sampler);
    if (delay) await p.route(delay.url, async r => { await sleep(delay.ms); await r.continue(); });
    for (const [url, patch] of routes || []) {
      await p.route(url, async r => {
        const res = await r.fetch(); const json = await res.json(); Object.assign(json.response, patch);
        await r.fulfill({ response: res, json });
      });
    }
    if (abort) await p.route(abort, r => r.abort());
    await p.goto(base + path, { waitUntil: 'commit' });
    const res = {};
    if (shots) { await sleep(1200); await p.screenshot({ path: dir + name + '-loading.png' }); res.during = await info(p); }
    await sleep(waitMs);
    res.end = await info(p);
    await p.screenshot({ path: dir + name + '.png' });
    if (after) res.more = await after(p);
    res.errors = errors;
    out[name] = res;
    await ctx.close();
  }

  const config = '**/api/v2/ui/config*';
  const slow = { url: config, ms: 3000 };
  await run('home', { delay: slow, shots: true, waitMs: 3500 });
  await run('search', { path: '/search?q=fess', delay: slow, shots: true, waitMs: 3500 });
  await run('help', { path: '/help', delay: slow, shots: true, waitMs: 3500 });
  await run('home-nodelay');
  await run('home-mobile', { viewport: { width: 375, height: 667 } });
  await run('search-mobile', { path: '/search?q=fess', viewport: { width: 375, height: 667 } });
  await run('home-dark', { scheme: 'dark', delay: slow, shots: true, waitMs: 3500 });
  await run('authme-slow', { delay: { url: '**/api/v2/auth/me*', ms: 3000 }, shots: true, waitMs: 3500 });
  await run('login-required', { routes: [[config, { login_required: true }]] });
  await run('logged-in', { routes: [['**/api/v2/auth/me*', { authenticated: true, user: { username: 'tester', name: 'tester', roles: [], permissions: [] } }]] });
  await run('error-page', { path: '/no-such-page-xyz' });
  await run('app-blocked', { abort: '**/assets/app.js', shots: true, waitMs: 5000 });
  await run('spa', { after: async p => {
    const seen = [];
    await p.evaluate(() => new MutationObserver(() => { window.__again = true; })
      .observe(document.documentElement, { attributes: true, attributeFilter: ['data-fess-loading'] }));
    await p.click('#help-link'); await sleep(800); seen.push(p.url());
    await p.click('#brand-link'); await sleep(800); seen.push(p.url());
    await p.fill('#contentQuery', 'fess'); await p.press('#contentQuery', 'Enter'); await sleep(1500); seen.push(p.url());
    await p.goBack(); await sleep(800); seen.push(p.url());
    return { seen, hiddenAgain: await p.evaluate(() => !!window.__again) };
  } });
  return out;
}
