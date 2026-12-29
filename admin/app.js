'use strict';
/* 电工通后台：原生 JS，无构建。每个控件都真调 /api/admin/* 接口，无假按钮。 */
const $ = (sel, el = document) => el.querySelector(sel);
const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
let token = localStorage.getItem('diangong_admin_token') || '';
let currentTab = 'stats';
const pageState = {}; // resource -> {page, q}

function toast(msg) {
  const t = $('#toast');
  t.textContent = msg; t.hidden = false;
  clearTimeout(t._timer); t._timer = setTimeout(() => { t.hidden = true; }, 3200);
}
async function api(path, opts = {}) {
  const res = await fetch(path, {
    method: opts.method || 'GET',
    headers: { 'Content-Type': opts.contentType || 'application/json', 'X-Admin-Token': token },
    body: opts.body === undefined ? undefined : (typeof opts.body === 'string' ? opts.body : JSON.stringify(opts.body)),
  });
  const json = await res.json().catch(() => ({ code: res.status, message: '响应解析失败' }));
  if (json.code !== 0) throw new Error(json.message || `请求失败 (${res.status})`);
  return json.data;
}
const listOf = (data) => (Array.isArray(data) ? data : (data.list || []));

// ------------------------------------------------------------ 资源定义
const STATUS_FIELD = { name: 'status', label: '状态', type: 'select', options: [[1, '上架/启用'], [0, '下架/停用']] };
const ACCESS_FIELD = { name: 'access_level', label: '访问级别（付费预留）', type: 'select', options: [['free', '免费'], ['vip', 'VIP（预留）']] };
const RESOURCES = {
  questions: {
    label: '题库', columns: ['id', 'stem', 'type', 'subject_id', 'chapter_id', 'difficulty', 'status'],
    fields: [
      { name: 'subject_id', label: '科目', type: 'select', source: 'subjects', required: true },
      { name: 'chapter_id', label: '章节 ID（可空）', type: 'number' },
      { name: 'type', label: '题型', type: 'select', options: [['single', '单选'], ['multi', '多选'], ['judge', '判断']] },
      { name: 'difficulty', label: '难度 1-3', type: 'number' },
      { name: 'stem', label: '题干', type: 'textarea', wide: true, required: true },
      { name: 'options', label: '选项（每行一个，判断题填 正确/错误）', type: 'lines', wide: true },
      { name: 'answer', label: '答案下标（单选 0 / 多选 0,2 / 判断 0=正确 1=错误；也可填 A / AC）', type: 'answer' },
      { name: 'explanation', label: '解析', type: 'textarea', wide: true },
      ACCESS_FIELD, STATUS_FIELD,
    ],
  },
  courses: {
    label: '课程', columns: ['id', 'title', 'subject_id', 'access_level', 'sort', 'status'],
    fields: [
      { name: 'title', label: '标题', required: true },
      { name: 'subject_id', label: '科目', type: 'select', source: 'subjects' },
      { name: 'cover_url', label: '封面 URL' },
      { name: 'intro', label: '简介', type: 'textarea', wide: true },
      { name: 'sort', label: '排序', type: 'number' }, ACCESS_FIELD, STATUS_FIELD,
    ],
  },
  lessons: {
    label: '课时', columns: ['id', 'title', 'course_id', 'duration_sec', 'sort'],
    fields: [
      { name: 'course_id', label: '所属课程', type: 'select', source: 'courses', required: true },
      { name: 'title', label: '标题', required: true },
      { name: 'video_url', label: '视频 URL（m3u8/mp4）', wide: true },
      { name: 'duration_sec', label: '时长（秒）', type: 'number' },
      { name: 'sort', label: '排序', type: 'number' }, ACCESS_FIELD,
    ],
  },
  institutions: {
    label: '机构', columns: ['id', 'name', 'city', 'phone', 'status'],
    fields: [
      { name: 'name', label: '名称', required: true }, { name: 'city', label: '城市' },
      { name: 'cover_url', label: '封面 URL' }, { name: 'phone', label: '电话' },
      { name: 'address', label: '地址', wide: true },
      { name: 'intro', label: '简介', type: 'textarea', wide: true }, STATUS_FIELD,
    ],
  },
  'class-types': {
    label: '班型', columns: ['id', 'name', 'institution_id', 'price_fen', 'duration_text'],
    fields: [
      { name: 'institution_id', label: '所属机构', type: 'select', source: 'institutions', required: true },
      { name: 'name', label: '班型名称', required: true },
      { name: 'price_fen', label: '价格（分，仅展示）', type: 'number' },
      { name: 'duration_text', label: '时长说明（如 约15天）' },
      { name: 'intro', label: '简介', type: 'textarea', wide: true },
    ],
  },
  books: {
    label: '图书', columns: ['id', 'title', 'author', 'price_fen', 'stock', 'status'],
    fields: [
      { name: 'title', label: '书名', required: true }, { name: 'author', label: '作者' },
      { name: 'cover_url', label: '封面 URL' },
      { name: 'price_fen', label: '价格（分，仅展示）', type: 'number' },
      { name: 'stock', label: '库存', type: 'number' },
      { name: 'intro', label: '简介', type: 'textarea', wide: true }, STATUS_FIELD,
    ],
  },
  banners: {
    label: 'Banner', columns: ['id', 'title', 'link_type', 'link_value', 'sort', 'status'],
    fields: [
      { name: 'title', label: '标题' }, { name: 'image_url', label: '图片 URL', wide: true },
      { name: 'link_type', label: '链接类型', type: 'select', options: [['page', 'App 页面'], ['url', '外部 URL'], ['course', '课程'], ['institution', '机构'], ['book', '图书'], ['article', '文章']] },
      { name: 'link_value', label: '链接值（路径/URL/ID）' },
      { name: 'sort', label: '排序', type: 'number' }, STATUS_FIELD,
    ],
  },
  shortcuts: {
    label: '首页快捷入口', columns: ['id', 'title', 'icon', 'link_type', 'link_value', 'sort', 'status'],
    fields: [
      { name: 'title', label: '标题' }, { name: 'icon', label: '图标（emoji 或名称）' },
      { name: 'link_type', label: '链接类型', type: 'select', options: [['page', 'App 页面'], ['url', '外部 URL']] },
      { name: 'link_value', label: '链接值（路径/URL）' },
      { name: 'sort', label: '排序', type: 'number' }, STATUS_FIELD,
    ],
  },
  articles: {
    label: '文章', columns: ['id', 'title', 'category', 'sort', 'status'],
    fields: [
      { name: 'title', label: '标题', required: true }, { name: 'category', label: '分类' },
      { name: 'content_html', label: '正文 HTML', type: 'textarea', wide: true },
      { name: 'sort', label: '排序', type: 'number' }, STATUS_FIELD,
    ],
  },
  'live-rooms': {
    label: '直播', columns: ['id', 'title', 'teacher', 'status', 'start_at'],
    fields: [
      { name: 'title', label: '标题', required: true }, { name: 'teacher', label: '讲师' },
      { name: 'status', label: '状态', type: 'select', options: [['scheduled', '已预约'], ['live', '直播中'], ['ended', '已结束']] },
      { name: 'start_at', label: '开播时间（ISO，如 2026-12-31T19:00:00+08:00）' },
      { name: 'cover_url', label: '封面 URL' },
      { name: 'play_url', label: '播放 URL（m3u8）', wide: true },
      { name: 'intro', label: '简介', type: 'textarea', wide: true },
    ],
  },
};
const TABS = [
  ['stats', '📊 概览'],
  ...Object.entries(RESOURCES).map(([k, v]) => [k, v.label]),
  ['users', '用户'], ['leads', '留资'], ['config', '运营开关'],
];

// ------------------------------------------------------------ 登录
async function tryEnter() {
  try {
    await api('/api/admin/stats');
    $('#login-view').hidden = true;
    $('#app-view').hidden = false;
    $('#conn-state').textContent = '已连接';
    renderTabs();
    await renderTab(currentTab);
  } catch (e) {
    $('#login-view').hidden = false;
    $('#app-view').hidden = true;
    if (token) $('#login-error').textContent = `登录失败：${e.message}`;
  }
}
$('#login-form').addEventListener('submit', async (e) => {
  e.preventDefault();
  token = $('#login-token').value.trim();
  $('#login-error').textContent = '';
  try {
    await api('/api/admin/stats');
    localStorage.setItem('diangong_admin_token', token);
    await tryEnter();
  } catch (err) { $('#login-error').textContent = `登录失败：${err.message}`; }
});
$('#logout-btn').addEventListener('click', () => {
  token = ''; localStorage.removeItem('diangong_admin_token');
  $('#login-token').value = ''; $('#login-error').textContent = '';
  tryEnter();
});

// ------------------------------------------------------------ 页签
function renderTabs() {
  $('#tabs').innerHTML = TABS.map(([k, label]) =>
    `<button data-tab="${k}" class="${k === currentTab ? 'active' : ''}">${esc(label)}</button>`).join('');
  $('#tabs').querySelectorAll('button').forEach((b) => b.addEventListener('click', () => {
    currentTab = b.dataset.tab; renderTabs(); renderTab(currentTab);
  }));
}
async function renderTab(tab) {
  const el = $('#content');
  el.innerHTML = '<div class="card">加载中…</div>';
  try {
    if (tab === 'stats') return await renderStats(el);
    if (tab === 'users') return await renderReadonly(el, '用户', '/api/admin/users',
      [['id', 'ID'], ['phone', '手机号'], ['nickname', '昵称'], ['province', '省份'], ['subject', '科目'], ['created_at', '注册时间']]);
    if (tab === 'leads') return await renderReadonly(el, '留资', '/api/admin/leads',
      [['id', 'ID'], ['name', '姓名'], ['phone', '手机号'], ['institution_name', '机构'], ['class_type_name', '班型'], ['note', '备注'], ['created_at', '时间']]);
    if (tab === 'config') return await renderConfig(el);
    return await renderResource(el, tab);
  } catch (e) {
    el.innerHTML = `<div class="card"><p class="error">加载失败：${esc(e.message)}</p></div>`;
  }
}

// ------------------------------------------------------------ 概览 / 配置 / 只读表
async function renderStats(el) {
  const s = await api('/api/admin/stats');
  const items = [['users', '注册用户'], ['questions', '题目'], ['courses', '课程'], ['leads', '留资'],
    ['exams', '模考交卷'], ['institutions', '机构'], ['books', '图书'], ['articles', '文章'],
    ['live_rooms', '直播间'], ['answers', '答题记录'], ['favorites', '收藏']];
  el.innerHTML = `<div class="stats-grid">${items.map(([k, label]) =>
    `<div class="stat"><div class="num">${esc(s[k] ?? 0)}</div><div class="label">${label}</div></div>`).join('')}</div>
    <div class="card" style="margin-top:16px"><h2>说明</h2>
    <p class="muted">免费服务期：付费入口开关默认关闭，entitlement 恒放行。题库在「题库」页签可增删改与 CSV 导入；运营开关在「运营开关」页签。</p></div>`;
}
async function renderReadonly(el, title, path, columns) {
  const st = pageState[path] || (pageState[path] = { page: 1 });
  const data = await api(`${path}?page=${st.page}&pageSize=20`);
  const rows = listOf(data);
  el.innerHTML = `<div class="card"><h2>${esc(title)}（共 ${data.total ?? rows.length} 条）</h2>
    <table><thead><tr>${columns.map(([, l]) => `<th>${esc(l)}</th>`).join('')}</tr></thead>
    <tbody>${rows.map((r) => `<tr>${columns.map(([k]) => `<td class="cell">${esc(r[k] ?? '')}</td>`).join('')}</tr>`).join('')
      || `<tr><td colspan="${columns.length}" class="muted">暂无数据</td></tr>`}</tbody></table>
    <div class="pager"><button class="btn" id="pg-prev" ${st.page <= 1 ? 'disabled' : ''}>上一页</button>
    <span class="muted">第 ${st.page} 页</span>
    <button class="btn" id="pg-next" ${rows.length < 20 ? 'disabled' : ''}>下一页</button></div></div>`;
  $('#pg-prev', el)?.addEventListener('click', () => { st.page--; renderTab(currentTab); });
  $('#pg-next', el)?.addEventListener('click', () => { st.page++; renderTab(currentTab); });
}
async function renderConfig(el) {
  const cfg = await api('/api/admin/config');
  const switches = [
    ['show_vip_entry', '显示 VIP 入口（付费预留）'],
    ['show_order_entry', '显示订单入口（付费预留）'],
    ['show_activation', '显示激活码入口（付费预留）'],
  ];
  el.innerHTML = `<div class="card"><h2>运营开关</h2>
    ${switches.map(([k, label]) => `<div class="switch-row"><span>${label}<div class="muted">${k}</div></span>
      <input type="checkbox" id="cfg-${k}" ${cfg[k] ? 'checked' : ''}></div>`).join('')}
    <div class="switch-row"><span>App 版本号<div class="muted">app_version</div></span>
      <input id="cfg-app_version" value="${esc(cfg.app_version)}" style="padding:8px;border:1px solid #d4d9e3;border-radius:8px"></div>
    <div class="form-actions"><button class="btn primary" id="cfg-save">保存配置</button></div>
    <p class="muted">保存后 App 通过 GET /api/config 拉取；打开付费开关前请先完成商品上架与支付接入（见契约付费预留说明）。</p></div>`;
  $('#cfg-save', el).addEventListener('click', async () => {
    const body = { app_version: $('#cfg-app_version', el).value.trim() };
    switches.forEach(([k]) => { body[k] = $(`#cfg-${k}`, el).checked; });
    try { await api('/api/admin/config', { method: 'PUT', body }); toast('配置已保存'); }
    catch (e) { toast(`保存失败：${e.message}`); }
  });
}

// ------------------------------------------------------------ 通用 CRUD
const sourceCache = {};
async function loadSource(source) {
  if (sourceCache[source]) return sourceCache[source];
  let rows;
  if (source === 'subjects') rows = listOf(await api('/api/subjects'));
  else rows = listOf(await api(`/api/admin/${source}?page=1&pageSize=200`));
  sourceCache[source] = rows.map((r) => [r.id, r.name || r.title || `#${r.id}`]);
  return sourceCache[source];
}
function cellText(resource, col, row) {
  const v = row[col];
  if (col === 'status' && resource !== 'live-rooms') {
    return v === 1 ? '<span class="badge">上架</span>' : '<span class="badge off">下架</span>';
  }
  if (col === 'status' && resource === 'live-rooms') {
    const map = { live: '<span class="badge live">直播中</span>', scheduled: '<span class="badge">已预约</span>', ended: '<span class="badge off">已结束</span>' };
    return map[v] || esc(v);
  }
  if (col === 'type') return esc({ single: '单选', multi: '多选', judge: '判断' }[v] || v);
  if (col === 'price_fen') return esc(v == null ? '' : `¥${(v / 100).toFixed(2)}`);
  return esc(v ?? '');
}
async function renderResource(el, resource) {
  const spec = RESOURCES[resource];
  const st = pageState[resource] || (pageState[resource] = { page: 1, q: '' });
  const qs = new URLSearchParams({ page: st.page, pageSize: 20 });
  if (st.q) qs.set('q', st.q);
  const data = await api(`/api/admin/${resource}?${qs}`);
  const rows = listOf(data);
  const colLabel = (c) => (spec.fields.find((f) => f.name === c)?.label || c).replace(/（.*）/, '');
  el.innerHTML = `
    <div class="card"><h2>${esc(spec.label)}（共 ${data.total ?? rows.length} 条）</h2>
      <div class="toolbar">
        <input type="search" id="search" placeholder="搜索…" value="${esc(st.q)}">
        <button class="btn" id="search-btn">搜索</button>
        <button class="btn primary" id="new-btn">＋ 新增</button>
      </div>
      <table><thead><tr>${spec.columns.map((c) => `<th>${esc(colLabel(c))}</th>`).join('')}<th>操作</th></tr></thead>
      <tbody>${rows.map((r) => `<tr>${spec.columns.map((c) => `<td class="cell">${cellText(resource, c, r)}</td>`).join('')}
        <td style="white-space:nowrap"><button class="btn" data-edit="${r.id}">编辑</button>
        <button class="btn danger" data-del="${r.id}">删除</button></td></tr>`).join('')
        || `<tr><td colspan="${spec.columns.length + 1}" class="muted">暂无数据</td></tr>`}</tbody></table>
      <div class="pager"><button class="btn" id="pg-prev" ${st.page <= 1 ? 'disabled' : ''}>上一页</button>
      <span class="muted">第 ${st.page} 页</span>
      <button class="btn" id="pg-next" ${rows.length < 20 ? 'disabled' : ''}>下一页</button></div>
    </div>
    <div id="form-slot"></div>
    ${resource === 'questions' ? importCardHtml() : ''}`;
  const rerender = () => renderResource(el, resource);
  $('#search-btn', el).addEventListener('click', () => { st.q = $('#search', el).value.trim(); st.page = 1; rerender(); });
  $('#search', el).addEventListener('keydown', (e) => { if (e.key === 'Enter') $('#search-btn', el).click(); });
  $('#pg-prev', el)?.addEventListener('click', () => { st.page--; rerender(); });
  $('#pg-next', el)?.addEventListener('click', () => { st.page++; rerender(); });
  $('#new-btn', el).addEventListener('click', () => renderForm(el, resource, null));
  el.querySelectorAll('[data-edit]').forEach((b) => b.addEventListener('click', () => {
    renderForm(el, resource, rows.find((r) => r.id === Number(b.dataset.edit)));
  }));
  el.querySelectorAll('[data-del]').forEach((b) => b.addEventListener('click', async () => {
    if (!confirm(`确认删除这条${spec.label}记录（ID ${b.dataset.del}）？`)) return;
    try {
      await api(`/api/admin/${resource}/${b.dataset.del}`, { method: 'DELETE' });
      delete sourceCache[resource]; toast('已删除'); rerender();
    } catch (e) { toast(`删除失败：${e.message}`); }
  }));
  if (resource === 'questions') bindImport(el, rerender);
}

async function renderForm(el, resource, row) {
  const spec = RESOURCES[resource];
  const slot = $('#form-slot', el);
  const fieldHtml = [];
  for (const f of spec.fields) {
    const val = row ? row[f.name] : '';
    let input;
    if (f.type === 'select') {
      const options = f.source ? await loadSource(f.source) : f.options;
      input = `<select name="${f.name}">${f.required ? '' : '<option value="">（不选）</option>'}
        ${options.map(([v, l]) => `<option value="${esc(v)}" ${String(val) === String(v) ? 'selected' : ''}>${esc(l)}</option>`).join('')}</select>`;
    } else if (f.type === 'textarea') {
      input = `<textarea name="${f.name}">${esc(val ?? '')}</textarea>`;
    } else if (f.type === 'lines') {
      input = `<textarea name="${f.name}" placeholder="每行一个选项">${esc(Array.isArray(val) ? val.join('\n') : '')}</textarea>`;
    } else if (f.type === 'answer') {
      input = `<input name="${f.name}" value="${esc(Array.isArray(val) ? val.join(',') : '')}" placeholder="0 / 0,2 / A / AC">`;
    } else if (f.type === 'number') {
      input = `<input name="${f.name}" type="number" value="${esc(val ?? '')}">`;
    } else {
      input = `<input name="${f.name}" value="${esc(val ?? '')}">`;
    }
    fieldHtml.push(`<label class="${f.wide ? 'wide' : ''}">${esc(f.label)}${f.required ? ' *' : ''}${input}</label>`);
  }
  slot.innerHTML = `<div class="card"><h2>${row ? `编辑${spec.label} #${row.id}` : `新增${spec.label}`}</h2>
    <form id="edit-form"><div class="form-grid">${fieldHtml.join('')}</div>
    <div class="form-actions"><button type="submit" class="btn primary">${row ? '保存修改' : '创建'}</button>
    <button type="button" class="btn" id="form-cancel">取消</button></div></form></div>`;
  slot.scrollIntoView({ behavior: 'smooth' });
  $('#form-cancel', slot).addEventListener('click', () => { slot.innerHTML = ''; });
  $('#edit-form', slot).addEventListener('submit', async (e) => {
    e.preventDefault();
    const fd = new FormData(e.target);
    const body = {};
    for (const f of spec.fields) {
      const raw = String(fd.get(f.name) ?? '').trim();
      if (f.required && !raw) return toast(`请填写：${f.label}`);
      if (f.type === 'number' || (f.type === 'select' && f.source)) body[f.name] = raw === '' ? null : Number(raw);
      else if (f.type === 'lines') body[f.name] = raw.split('\n').map((s) => s.trim()).filter(Boolean);
      else if (f.type === 'answer') {
        body[f.name] = raw; // 服务端统一归一化为下标数组（兼容 0,2 / AC / 正确）
      } else if (f.name === 'status' && resource !== 'live-rooms') body[f.name] = Number(raw);
      else body[f.name] = raw;
    }
    try {
      if (row) await api(`/api/admin/${resource}/${row.id}`, { method: 'PUT', body });
      else await api(`/api/admin/${resource}`, { method: 'POST', body });
      delete sourceCache[resource];
      toast(row ? '已保存' : '已创建');
      renderResource(el, resource);
    } catch (err) { toast(`保存失败：${err.message}`); }
  });
}

// ------------------------------------------------------------ CSV 导入
function importCardHtml() {
  return `<div class="card"><h2>题库 CSV 导入</h2>
    <p class="muted">表头：subject_code,chapter,type,stem,options,answer,explanation,difficulty（也支持中文表头）。
    subject_code 填 dydg（低压）/ gydg（高压）/ hg（焊工）；选项用 | 分隔；答案为选项下标（从 0 起，单选 2、多选 0,2、判断 0=正确 1=错误）；
    题型填 single/multi/judge。导入不去重，重复导入会新增。</p>
    <div class="toolbar">
      <input type="file" id="import-file" accept=".csv,text/csv,text/plain">
      <button class="btn" id="import-template">下载导入模板 CSV</button>
    </div>
    <textarea id="import-text" style="width:100%;min-height:120px;padding:10px;border:1px solid #d4d9e3;border-radius:8px"
      placeholder="选择 CSV 文件后内容会出现在这里，也可以直接粘贴 CSV 文本"></textarea>
    <div class="form-actions"><button class="btn primary" id="import-btn">开始导入</button></div>
    <pre class="result" id="import-result" hidden></pre></div>`;
}
function bindImport(el, rerender) {
  $('#import-file', el).addEventListener('change', async (e) => {
    const file = e.target.files[0];
    if (!file) return;
    $('#import-text', el).value = await file.text();
    toast(`已读取文件 ${file.name}，点「开始导入」提交`);
  });
  $('#import-template', el).addEventListener('click', () => {
    const csv = 'subject_code,chapter,type,stem,options,answer,explanation,difficulty\n'
      + 'dydg,安全用电,single,示例题干（请替换）,A. 选项一|B. 选项二|C. 选项三|D. 选项四,0,示例解析,1\n'
      + 'dydg,安全用电,multi,示例多选题干（请替换）,A. 选项一|B. 选项二|C. 选项三|D. 选项四,"0,2",示例解析,1\n'
      + 'dydg,安全用电,judge,示例判断题题干（请替换）,正确|错误,0,示例解析,1\n';
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob(['\uFEFF' + csv], { type: 'text/csv;charset=utf-8' }));
    a.download = '题库导入模板.csv'; a.click();
    URL.revokeObjectURL(a.href);
  });
  $('#import-btn', el).addEventListener('click', async () => {
    const text = $('#import-text', el).value.trim();
    if (!text) return toast('请先选择 CSV 文件或粘贴 CSV 文本');
    const resultEl = $('#import-result', el);
    try {
      const r = await api('/api/admin/questions/import', { method: 'POST', body: text, contentType: 'text/csv; charset=utf-8' });
      resultEl.hidden = false;
      resultEl.textContent = `导入成功 ${r.imported} 道，失败/跳过 ${r.failed} 道`
        + (r.errors.length ? `\n${r.errors.join('\n')}` : '');
      toast(`导入完成：成功 ${r.imported}，失败 ${r.failed}`);
      if (r.imported > 0) setTimeout(rerender, 600);
    } catch (e) {
      resultEl.hidden = false; resultEl.textContent = `导入失败：${e.message}`;
    }
  });
}

tryEnter();
