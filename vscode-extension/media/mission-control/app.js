'use strict';
// Mission Control webview entry: receives the model from the extension host and renders the dashboard.
(function (root) {
  const vscode = root.acquireVsCodeApi();
  const ui = Object.assign({ page: document.body.dataset.page || 'overview', filter: '' }, vscode.getState() || {});
  const app = document.getElementById('app');
  let model;
  let focus;
  let failed = false;
  const failedPages = new Set();

  function act(action, data) {
    if (action === 'page') {
      if (data.state) Object.assign(ui, data.state);
      ui.page = data.page;
      focus = data.target || (data.focus ? `#tab-${data.page}` : undefined);
      vscode.postMessage({ type: 'page', page: data.page });
    } else if (action === 'filter') {
      ui.filter = data.value;
      focus = 'input.search';
    } else if (action === 'local') {
      Object.assign(ui, data.state);
      focus = data.focus;
    } else if (action === 'remember') {
      ui[data.key] = data.value;
      vscode.setState(ui);
      return;
    } else {
      if (action === 'exploreGraph') {
        focus = data.id !== undefined ? '#node-detail' : '#node-search';
        delete ui.graphDraft;
        vscode.setState(ui);
      }
      vscode.postMessage(Object.assign({ type: action }, data || {}));
      return;
    }
    vscode.setState(ui);
    render();
  }

  /** Where keyboard focus is, so a redraw from a new model can put it back (and the caret, in text fields). */
  function rememberFocus() {
    const el = document.activeElement;
    if (!el || el === document.body || !app.contains(el)) return undefined;
    const caret = el instanceof HTMLInputElement && el.selectionStart !== null ? [el.selectionStart, el.selectionEnd] : undefined;
    return { id: el.id, tag: el.tagName, label: el.getAttribute('aria-label') || el.textContent, caret };
  }

  function restoreFocus(kept) {
    if (!kept) return;
    const sameLabel = kept.id ? [] : [...app.querySelectorAll(kept.tag)].filter(el => (el.getAttribute('aria-label') || el.textContent) === kept.label);
    const target = kept.id ? document.getElementById(kept.id) : sameLabel.length === 1 ? sameLabel[0] : undefined;
    if (!target) return;
    target.focus();
    if (kept.caret && target instanceof HTMLInputElement && target.selectionStart !== null) target.setSelectionRange(kept.caret[0], kept.caret[1]);
  }

  function retryNotice() {
    const { h, button } = root.mcUi;
    return h('div', { class: 'notice error', role: 'alert' }, 'Mission Control could not read the workspace.',
      button('Retry', () => act('refresh'), { icon: 'refresh' }));
  }

  function render() {
    if (failed) {
      app.replaceChildren(retryNotice());
      return;
    }
    if (!model) {
      app.replaceChildren(root.mcUi.h('p', { class: 'muted loading', role: 'status' }, 'Reading the workspace...'));
      return;
    }
    const kept = rememberFocus();
    const opened = new Set([...app.querySelectorAll('details[open] > summary')].map(summary => summary.textContent));
    const scroll = [...app.querySelectorAll('[data-scroll]')].map(el => [el.dataset.scroll, el.scrollTop, el.scrollLeft]);
    app.replaceChildren(root.mcPages.dashboard(model, act, ui));
    for (const [key, top, left] of scroll) {
      const region = app.querySelector(`[data-scroll="${CSS.escape(key)}"]`);
      if (region) region.scrollTo(left, top);
    }
    if (failedPages.has(ui.page)) app.querySelector('#page').replaceChildren(retryNotice());
    app.querySelectorAll('details > summary').forEach(summary => { if (opened.has(summary.textContent)) summary.parentElement.open = true; });
    const target = focus && app.querySelector(focus);
    if (target) {
      target.focus();
      if (target instanceof HTMLInputElement && target.selectionStart !== null) {
        const same = kept && kept.caret && (!kept.id || kept.id === target.id);
        target.setSelectionRange(same ? kept.caret[0] : target.value.length, same ? kept.caret[1] : target.value.length);
      }
    } else {
      restoreFocus(kept);
    }
    focus = undefined;
  }

  root.addEventListener('message', event => {
    const trustedOrigin = root.location.origin;
    if (event.origin !== trustedOrigin) return;
    const message = event.data;
    if (!message || typeof message !== 'object') return;
    if (message.type === 'model' && message.model && message.model.schema === 1) {
      model = message.model;
      failed = false;
      for (const page of failedPages) {
        if (page === 'visuals' ? model.graph : model[page]) failedPages.delete(page);
      }
      render();
    } else if (message.type === 'readError') {
      if (message.page) failedPages.add(message.page);
      else failed = !model || !!model.work.issuesLoading;
      render();
    } else if (message.type === 'page' && typeof message.page === 'string') {
      ui.page = message.page;
      vscode.setState(ui);
      render();
    }
  });

  render();
  vscode.postMessage({ type: 'ready', page: ui.page });
})(window);
