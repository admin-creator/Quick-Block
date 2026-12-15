// No innerHTML anywhere: all server data is inserted as text.
const main = document.querySelector('#main');
const nav = document.querySelector('#nav');
const statusBox = document.querySelector('#status');
let me = null;

function el(tag, props = {}, ...children) {
  const node = document.createElement(tag);
  for (const [key, value] of Object.entries(props)) {
    if (key.startsWith('on')) node.addEventListener(key.slice(2), value);
    else if (key in node && typeof value !== 'string') node[key] = value;
    else node.setAttribute(key, value);
  }
  node.append(...children.flat().filter((c) => c !== null && c !== undefined && c !== false));
  return node;
}

function say(message, isError = false) {
  statusBox.textContent = message;
  statusBox.classList.toggle('error', isError);
}

async function api(method, path, body) {
  let res;
  try {
    res = await fetch(`/api/admin${path}`, {
      method,
      headers: {
        ...(body ? { 'Content-Type': 'application/json' } : {}),
        ...(me ? { 'X-CSRF-Token': me.csrfToken } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
    });
  } catch {
    throw Object.assign(new Error('Cannot reach the server.'), { status: 0 });
  }
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const error = Object.assign(new Error(data.message ?? 'Request failed.'), { status: res.status, fields: data.fields });
    if (res.status === 401 && me) { me = null; showLogin(); }
    throw error;
  }
  return data;
}

/** Runs an action with a visible saving / saved / failed status and blocks double submits. */
async function run(button, working, done, action) {
  if (button) button.disabled = true;
  say(working);
  try { await action(); if (done) say(done); } catch (error) { say(error.message, true); showFieldErrors(error.fields); }
  finally { if (button) button.disabled = false; }
}

function showFieldErrors(fields) {
  main.querySelectorAll('.field-error').forEach((n) => { n.textContent = ''; });
  main.querySelectorAll('[aria-invalid]').forEach((n) => n.removeAttribute('aria-invalid'));
  for (const [name, message] of Object.entries(fields ?? {})) {
    const input = main.querySelector(`[name="${name}"]`);
    if (!input) continue;
    input.setAttribute('aria-invalid', 'true');
    input.parentElement.querySelector('.field-error').textContent = message;
  }
}

function field(label, name, input, hint) {
  input.name = name;
  input.id = `f-${name}`;
  input.setAttribute('aria-describedby', `e-${name}`);
  return el('div', {}, el('label', { for: input.id }, label), input,
    hint ? el('div', { class: 'muted' }, hint) : null,
    el('div', { class: 'field-error', id: `e-${name}` }));
}

const money = (minor, currency) => {
  const exponent = me.options.currencies[currency] ?? 2;
  return new Intl.NumberFormat('en-IN', { style: 'currency', currency }).format(minor / 10 ** exponent);
};

function showLogin() {
  nav.hidden = true;
  const email = el('input', { type: 'email', autocomplete: 'username', required: true });
  const password = el('input', { type: 'password', autocomplete: 'current-password', required: true });
  const submit = el('button', { class: 'primary', type: 'submit' }, 'Sign in');
  main.replaceChildren(el('form', {
    class: 'card', onsubmit: (e) => {
      e.preventDefault();
      run(submit, 'Signing in…', '', async () => {
        await api('POST', '/login', { email: email.value, password: password.value });
        await start();
      });
    },
  }, el('h2', {}, 'Sign in'), field('E-mail', 'email', email), field('Password', 'password', password), el('p', {}, submit)));
}

async function showPlans() {
  const { plans } = await api('GET', '/plans');
  const canEdit = me.role !== 'viewer';
  const card = (p) => {
    const toggle = el('button', {
      disabled: !canEdit || !p.published,
      onclick: (e) => {
        const next = !p.enabled;
        if (!confirm(`${next ? 'Enable' : 'Disable'} “${p.draft.name.en}”? This takes effect in the app immediately.`)) return;
        run(e.target, 'Saving…', next ? 'Plan enabled.' : 'Plan disabled.', async () => {
          await api('POST', `/plans/${p.id}/enabled`, { enabled: next, revision: p.revision });
          await showPlans();
        });
      },
    }, p.enabled ? 'Disable' : 'Enable');
    return el('article', { class: 'card row spread' },
      el('div', {}, el('h3', {}, p.draft.name.en),
        el('div', {}, `${money(p.draft.priceMinor, p.draft.currency)} · ${p.draft.period}`),
        el('div', { class: 'row' },
          el('span', { class: 'badge' }, p.enabled ? 'Live in app' : p.published ? 'Disabled' : 'Never published'),
          p.published && p.hasUnpublishedChanges ? el('span', { class: 'badge' }, 'Unpublished changes') : null)),
      el('div', { class: 'row' },
        canEdit ? el('button', { onclick: () => showEditor(p) }, 'Edit') : null,
        el('button', { onclick: () => showPreview(p) }, 'Preview'),
        canEdit ? toggle : null,
        me.role === 'owner' ? el('button', {
          class: 'danger', onclick: (e) => {
            if (!confirm(`Remove “${p.draft.name.en}”? It disappears from the app. The audit log keeps a record.`)) return;
            run(e.target, 'Removing…', 'Plan removed.', async () => { await api('DELETE', `/plans/${p.id}`); await showPlans(); });
          },
        }, 'Remove') : null));
  };
  main.replaceChildren(
    el('div', { class: 'row spread' }, el('h2', {}, 'Subscription plans'),
      canEdit ? el('button', { class: 'primary', onclick: () => showEditor(null) }, 'New plan') : null),
    el('p', { class: 'muted' }, 'The price charged on iPhone is the one set in App Store Connect for the product ID. Keep the list price here in step with it.'),
    ...(plans.length ? plans.map(card) : [el('p', { class: 'card' }, 'No plans yet.')]));
}

function previewColumn(title, plan, other) {
  if (!plan) return el('div', { class: 'card' }, el('h3', {}, title), el('p', { class: 'muted' }, 'Nothing published yet.'));
  const mark = (changed) => (changed && other ? 'changed' : '');
  const differs = (pick) => other && JSON.stringify(pick(plan)) !== JSON.stringify(pick(other));
  return el('div', { class: 'card preview' }, el('h3', {}, title),
    ...['en', 'hi'].map((lang) => el('section', { lang, class: mark(differs((p) => [p.name, p.features])) },
      el('div', { class: 'muted' }, `${lang === 'en' ? 'English' : 'Hindi'}${lang === 'hi' && !plan.name.hi && !plan.features.hi.length ? ' (empty, English is shown)' : ''}`),
      el('strong', {}, plan.name[lang] || plan.name.en),
      el('ul', {}, (plan.features[lang].length ? plan.features[lang] : plan.features.en).map((f) => el('li', {}, f))))),
    el('p', { class: `price ${mark(differs((p) => [p.priceMinor, p.currency, p.period]))}` },
      `${money(plan.priceMinor, plan.currency)} / ${plan.period}`),
    el('p', { class: mark(differs((p) => p.appleProductId)) }, `Product ID: ${plan.appleProductId}`),
    el('p', { class: mark(differs((p) => p.paymentUrl)) }, `Web payment URL: ${plan.paymentUrl || 'none'} (not sent to the iPhone app)`));
}

function showPreview(p) {
  say('');
  const publish = me.role !== 'viewer' && p.hasUnpublishedChanges ? el('button', {
    class: 'primary', onclick: (e) => run(e.target, 'Publishing…', 'Published.', async () => {
      await api('POST', `/plans/${p.id}/publish`, { revision: p.revision });
      await showPlans();
    }),
  }, 'Publish changes') : null;
  main.replaceChildren(
    el('h2', {}, 'Preview before publishing'),
    el('div', { class: 'grid' }, previewColumn('Published now', p.published, p.draft), previewColumn('Draft', p.draft, p.published)),
    el('div', { class: 'row' }, publish, el('button', { onclick: () => showPlans() }, 'Back to plans')),
    el('p', { class: 'muted' }, p.enabled ? '' : 'This plan is not enabled, so the app does not show it yet.'));
}

function showEditor(existing) {
  say('');
  const d = existing?.draft ?? {
    name: { en: '', hi: '' }, priceMinor: 0, currency: 'INR', period: 'monthly',
    features: { en: [], hi: [] }, appleProductId: '', paymentUrl: '', sortOrder: 0,
  };
  const options = (list, selected) => list.map((v) => el('option', { value: v, selected: v === selected }, v));
  const inputs = {
    'name.en': el('input', { value: d.name.en, maxlength: '60' }),
    'name.hi': el('input', { value: d.name.hi, maxlength: '60', lang: 'hi' }),
    priceMinor: el('input', { type: 'number', min: '0', step: '0.01', value: d.priceMinor ? String(d.priceMinor / 10 ** me.options.currencies[d.currency]) : '' }),
    currency: el('select', {}, options(Object.keys(me.options.currencies), d.currency)),
    period: el('select', {}, options(me.options.periods, d.period)),
    sortOrder: el('input', { type: 'number', min: '0', max: '999', value: String(d.sortOrder) }),
    'features.en': el('textarea', { rows: '5' }, d.features.en.join('\n')),
    'features.hi': el('textarea', { rows: '5', lang: 'hi' }, d.features.hi.join('\n')),
    appleProductId: el('input', { value: d.appleProductId }),
    paymentUrl: el('input', { type: 'url', value: d.paymentUrl }),
  };
  const read = () => {
    const v = (k) => inputs[k].value;
    const lines = (k) => v(k).split('\n').map((s) => s.trim()).filter(Boolean);
    return {
      name: { en: v('name.en'), hi: v('name.hi') },
      priceMinor: Math.round(Number(v('priceMinor')) * 10 ** me.options.currencies[v('currency')]),
      currency: v('currency'), period: v('period'),
      features: { en: lines('features.en'), hi: lines('features.hi') },
      appleProductId: v('appleProductId'), paymentUrl: v('paymentUrl'), sortOrder: Number(v('sortOrder')),
    };
  };
  const save = el('button', { class: 'primary', type: 'submit' }, 'Save draft and preview');
  main.replaceChildren(el('form', {
    class: 'card', novalidate: true, onsubmit: (e) => {
      e.preventDefault();
      showFieldErrors();
      run(save, 'Saving draft…', '', async () => {
        const saved = existing
          ? await api('PUT', `/plans/${existing.id}`, { plan: read(), revision: existing.revision })
          : await api('POST', '/plans', { plan: read() });
        showPreview(saved);
        say('Draft saved. The app does not change until you publish.');
      });
    },
  },
  el('h2', {}, existing ? 'Edit plan' : 'New plan'),
  el('div', { class: 'grid' },
    field('Name (English)', 'name.en', inputs['name.en']),
    field('Name (Hindi)', 'name.hi', inputs['name.hi']),
    field('List price', 'priceMinor', inputs.priceMinor),
    field('Currency', 'currency', inputs.currency),
    field('Billing period', 'period', inputs.period),
    field('Display order', 'sortOrder', inputs.sortOrder),
    field('Features (English, one per line)', 'features.en', inputs['features.en']),
    field('Features (Hindi, one per line)', 'features.hi', inputs['features.hi']),
    field('App Store product ID', 'appleProductId', inputs.appleProductId),
    field('Web payment URL (optional)', 'paymentUrl', inputs.paymentUrl,
      me.options.paymentHosts.length ? `Allowed hosts: ${me.options.paymentHosts.join(', ')}` : 'No hosts configured on the server.')),
  el('p', { class: 'row' }, save, el('button', { type: 'button', onclick: () => showPlans() }, 'Cancel'))));
}

function showAccount() {
  const current = el('input', { type: 'password', autocomplete: 'current-password' });
  const next = el('input', { type: 'password', autocomplete: 'new-password' });
  const save = el('button', { class: 'primary', type: 'submit' }, 'Change password');
  const form = el('form', {
    class: 'card', onsubmit: (e) => {
      e.preventDefault();
      showFieldErrors();
      run(save, 'Saving…', 'Password changed. Other sessions were signed out.', async () => {
        await api('POST', '/password', { current: current.value, next: next.value });
        form.reset();
      });
    },
  }, el('h2', {}, 'My account'), el('p', {}, `${me.email} · ${me.role}`),
  field('Current password', 'current', current), field('New password', 'next', next, 'At least 12 characters.'), el('p', {}, save));
  main.replaceChildren(form);
}

async function showTeam() {
  const { admins } = await api('GET', '/admins');
  const email = el('input', { type: 'email', autocomplete: 'off' });
  const password = el('input', { type: 'password', autocomplete: 'new-password' });
  const role = el('select', {}, ['viewer', 'editor', 'owner'].map((r) => el('option', { value: r }, r)));
  const add = el('button', { class: 'primary', type: 'submit' }, 'Add admin');
  main.replaceChildren(el('h2', {}, 'Admins'),
    ...admins.map((a) => el('div', { class: 'card row spread' },
      el('span', {}, `${a.email} · ${a.role}${a.active ? '' : ' · disabled'}`),
      a.email === me.email ? null : el('button', {
        onclick: (e) => {
          if (!confirm(`${a.active ? 'Disable' : 'Enable'} ${a.email}?`)) return;
          run(e.target, 'Saving…', 'Saved.', async () => { await api('POST', `/admins/${a.id}/active`, { active: !a.active }); await showTeam(); });
        },
      }, a.active ? 'Disable' : 'Enable'))),
    el('form', {
      class: 'card', onsubmit: (e) => {
        e.preventDefault();
        showFieldErrors();
        run(add, 'Saving…', 'Admin added.', async () => {
          await api('POST', '/admins', { email: email.value, password: password.value, role: role.value });
          await showTeam();
        });
      },
    }, el('h3', {}, 'Add an admin'), field('E-mail', 'email', email), field('Temporary password', 'password', password), field('Role', 'role', role), el('p', {}, add)));
}

async function showAudit() {
  const { entries } = await api('GET', '/audit');
  main.replaceChildren(el('h2', {}, 'Audit log (latest 200)'), el('div', { class: 'card' }, el('table', {},
    el('thead', {}, el('tr', {}, ['When', 'Who', 'Action', 'Target'].map((h) => el('th', { scope: 'col' }, h)))),
    el('tbody', {}, entries.map((e) => el('tr', {},
      el('td', {}, new Date(e.at).toLocaleString()), el('td', {}, e.actor),
      el('td', {}, e.action, e.detail ? el('details', {}, el('summary', {}, 'Details'), el('code', {}, e.detail)) : null),
      el('td', {}, e.target ?? ''))))))); 
}

const views = { plans: showPlans, account: showAccount, team: showTeam, audit: showAudit };
nav.addEventListener('click', (e) => {
  const view = e.target.dataset.view;
  if (view) { say(''); Promise.resolve(views[view]()).catch((error) => say(error.message, true)); }
});
document.querySelector('#logout').addEventListener('click', (e) => run(e.target, 'Signing out…', 'Signed out.', async () => {
  await api('POST', '/logout');
  me = null;
  showLogin();
}));

async function start() {
  try { me = await api('GET', '/me'); } catch (error) {
    showLogin();
    if (error.status !== 401) say(error.message, true);
    return;
  }
  nav.hidden = false;
  document.querySelector('#who').textContent = `${me.email} (${me.role})`;
  nav.querySelectorAll('[data-owner]').forEach((b) => { b.hidden = me.role !== 'owner'; });
  say('');
  await showPlans();
}
start();
