const api = globalThis.browser ?? globalThis.chrome;
const RULESET = 'ads_trackers';
const box = document.querySelector('#enabled');
const error = document.querySelector('#error');

for (const node of document.querySelectorAll('[data-msg]')) {
  node.textContent = api.i18n.getMessage(node.dataset.msg) || node.textContent;
}

async function refresh() {
  box.checked = (await api.declarativeNetRequest.getEnabledRulesets()).includes(RULESET);
}

box.addEventListener('change', async () => {
  error.hidden = true;
  try {
    await api.declarativeNetRequest.updateEnabledRulesets(
      box.checked ? { enableRulesetIds: [RULESET] } : { disableRulesetIds: [RULESET] });
  } catch {
    error.hidden = false;
  }
  await refresh();
});

refresh().catch(() => { error.hidden = false; });
