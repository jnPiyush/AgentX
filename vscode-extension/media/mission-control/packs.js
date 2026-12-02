'use strict';
// Mission Control Skills & packs page: skills the chat used, installed plugins (expertise packs) with their actions, and the skill library.
(function (root) {
  const { h, icon, button, plural, pill, section } = root.mcUi;

  /** Skills read in the selected request and how often across the chat. */
  function skillsUsed(model, ui) {
    const telemetry = model.telemetry;
    if (!telemetry) return section('Skills used', h('p', { class: 'muted', role: 'status' }, 'Reading chat transcripts...'));
    if (!telemetry.available) return section('Skills used', h('p', { class: 'muted' }, telemetry.reason || 'No chat transcripts yet.'));
    const requests = telemetry.requests;
    const selected = requests.find(request => request.index === ui.request) || requests[requests.length - 1];
    const counts = new Map();
    for (const request of requests) for (const name of request.skills) counts.set(name, (counts.get(name) || 0) + 1);
    const chat = [...counts].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]));
    return section('Skills used', [
      h('p', { class: 'muted' }, selected ? `Request ${selected.index}: ${selected.prompt.slice(0, 90)}` : 'This chat has no requests yet.'),
      selected && selected.skills.length ? h('div', { class: 'chips' }, selected.skills.map(name => pill(name, 'good'))) : h('p', { class: 'muted' }, 'No skills were read in this request.'),
      h('p', { class: 'muted' }, `Across this chat: ${plural(chat.length, 'skill')} in ${plural(requests.length, 'request')}. Pick another request on the Telemetry page.`),
      chat.length ? h('div', { class: 'chips' }, chat.map(([name, count]) => pill(`${name} x${count}`))) : null], { count: chat.length });
  }

  function pluginRow(plugin, act) {
    const parts = [[plugin.agents.length, 'agent'], [plugin.skills.length, 'skill'], [plugin.templates.length, 'template']].filter(([count]) => count).map(([count, noun]) => plural(count, noun));
    return h('li', null, h('span', { class: 'grow' }, h('strong', null, plugin.name), plugin.version ? h('span', { class: 'muted' }, ` ${plugin.version}`) : null,
      pill(plugin.enabled ? 'enabled' : 'disabled', plugin.enabled ? 'good' : 'warn'),
      h('span', { class: 'muted clamp' }, ` ${parts.join(', ') || 'no agents, skills or templates'}${plugin.disabledReason ? `; ${plugin.disabledReason}` : ''}`)),
    button(plugin.enabled ? 'Disable' : 'Enable', () => act('pluginAction', { name: plugin.name, action: plugin.enabled ? 'disable' : 'enable' }), { icon: 'power', id: `toggle-${plugin.name}` }),
    button(`Uninstall ${plugin.name}`, () => act('pluginAction', { name: plugin.name, action: 'uninstall' }), { kind: 'icon', icon: 'trash', id: `uninstall-${plugin.name}` }));
  }

  /** Installed plugins with enable, disable and uninstall, plus install from a folder or a bundled example. */
  function plugins(model, act) {
    const packs = model.packs;
    if (!packs) return section('Expertise packs', h('p', { class: 'muted', role: 'status' }, model.availability === 'ready' ? 'Reading plugins...' : 'Plugins need the Frontier CLI.'));
    const installed = new Set(packs.plugins.map(plugin => plugin.name));
    const examples = packs.examples.filter(example => !installed.has(example.name));
    return section('Expertise packs', [h('div', { class: 'toolbar' }, h('p', { class: 'muted grow' }, 'Plugins add agents, skills and templates. Install reviews the id, version, hash and tools before anything changes.'),
      button('Install plugin...', () => act('pluginInstall', { from: 'folder' }), { kind: 'primary', icon: 'download' })),
    packs.error ? h('div', { class: 'notice error' }, icon('alert'), h('div', null, packs.error)) : null,
    packs.plugins.length ? h('ul', { class: 'rows' }, packs.plugins.map(plugin => pluginRow(plugin, act))) : h('p', { class: 'muted' }, 'No plugins installed.'),
    examples.length ? h('details', { class: 'group' }, h('summary', null, h('span', null, 'Examples in this workspace'), h('span', { class: 'count' }, String(examples.length))),
      h('ul', { class: 'rows' }, examples.map(example => h('li', null, h('span', { class: 'grow' }, h('strong', null, example.name),
        example.description ? h('span', { class: 'muted clamp' }, ` ${example.description}`) : null),
      button(`Install ${example.name}`, () => act('pluginInstall', { from: 'example', path: example.path }), { icon: 'download' }))))) : null],
    { count: packs.plugins.length });
  }

  function libraryList(title, items, filter, act) {
    const shown = items.filter(item => !filter || `${item.name} ${item.group} ${item.description || ''}`.toLowerCase().includes(filter));
    const groups = [...new Set(shown.map(item => item.group))];
    return section(title, shown.length ? groups.map(group => {
      const members = shown.filter(item => item.group === group);
      return h('details', { class: 'group', open: !!filter || groups.length <= 3 }, h('summary', null, h('span', null, group), h('span', { class: 'count' }, String(members.length))),
        h('ul', { class: 'rows' }, members.map(item => h('li', null,
          h('span', { class: 'grow' }, h('strong', null, item.name), item.description ? h('span', { class: 'muted clamp' }, ` ${item.description}`) : null),
          button(`Open ${item.name}`, () => act('openFile', { path: item.path }), { kind: 'icon', icon: 'file' })))));
    }) : h('p', { class: 'muted' }, filter ? 'Nothing matches the filter.' : 'Nothing found.'), { count: shown.length });
  }

  function library(model, act, ui) {
    if (!model.library) return h('p', { class: 'muted loading', role: 'status' }, 'Reading skills and templates...');
    const filter = (ui.filter || '').trim().toLowerCase();
    const search = h('input', { type: 'search', class: 'search', placeholder: 'Filter skills and templates', 'aria-label': 'Filter skills and templates', value: ui.filter || '' });
    search.addEventListener('input', event => { if (!event.isComposing) act('filter', { value: search.value }); });
    search.addEventListener('compositionend', () => act('filter', { value: search.value }));
    return [h('div', { class: 'toolbar' }, icon('search'), search, h('span', { class: 'spacer' }),
      button('Add skill', () => act('command', { id: 'frontier.addSkill' }), { icon: 'plus' }),
      button('Add agent', () => act('command', { id: 'frontier.addAgent' }), { icon: 'plus' })),
    libraryList('Skills', model.library.skills, filter, act), libraryList('Templates', model.library.templates, filter, act)];
  }

  /** Skills & packs page: what this request used, the packs you have, then everything you could use. */
  function page(model, act, ui) {
    if (!model.workspace) return root.mcViews.unavailable(model, act);
    return [h('div', { class: 'grid' }, skillsUsed(model, ui), plugins(model, act)), library(model, act, ui)];
  }

  root.mcPacks = { page };
})(typeof window === 'undefined' ? globalThis : window);
