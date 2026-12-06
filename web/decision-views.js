const decisionState = {
  values: {},
  defaults: {},
  value(key) { return this.values[key] ?? this.defaults[key]; },
  read(params) {
    for (const key of Object.keys(this.defaults)) if (params.has(key)) this.values[key] = params.get(key);
  },
  write(params) {
    for (const [key, value] of Object.entries(this.values)) {
      if (value !== this.defaults[key]) params.set(key, value);
    }
  },
  reset() { this.values = {}; },
};

function decisionSelect(key, title, choices) {
  const value = decisionState.value(key);
  return `<label>${esc(title)}<select data-decision="${esc(key)}">${choices.map(([id, label]) =>
    `<option value="${esc(id)}"${String(value) === String(id) ? ' selected' : ''}>${esc(label)}</option>`).join('')}</select></label>`;
}

function bindDecisionControls() {
  const controls = document.querySelectorAll('[data-decision]');
  controls.forEach(control => control.onchange = () => {
    if (control.reportValidity && !control.reportValidity()) return;
    const key = control.dataset.decision;
    decisionState.values[key] = control.value;
    tableState = {};
    tablePage = 0;
    renderContent();
    syncURL();
    document.querySelector(`[data-decision="${key}"]`)?.focus({preventScroll: true});
  });
}

function simpleTable(headings, entries) {
  if (!entries.length) return '<p class="empty">No records in this selection. Change the period or clear the filters.</p>';
  return `<div class="table-scroll decision-table"><table><thead><tr>${headings.map(h =>
    `<th scope="col">${esc(h)}</th>`).join('')}</tr></thead><tbody>${entries.map(([label, ...cells]) =>
    `<tr><th scope="row">${esc(label)}</th>${cells.map(value => `<td>${esc(value ?? 'N/A')}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
}

function decisionBridge(entries, formatter, unit) {
  const bounds = entries.flatMap(([,value,start=0]) => [start,start+value]);
  const min = Math.min(0,...bounds), max = Math.max(1,...bounds), span = max-min;
  return `<div class="table-scroll decision-bridge"><table><thead><tr><th scope="col">Component</th>
    <th scope="col">${esc(unit)}</th><th scope="col">Magnitude</th></tr></thead><tbody>
    ${entries.map(([label, value, start = 0]) => `<tr><th scope="row">${esc(label)}</th>
    <td class="numeric">${esc(formatter(value))}</td><td aria-hidden="true"><span class="decision-bar ${value < 0 ? 'adverse' : ''}"
    style="--decision-width:${Math.abs(value) / span * 100}%;margin-inline-start:${(Math.min(start,start+value)-min) / span * 100}%"></span></td></tr>`).join('')}
    </tbody></table></div>`;
}

function waterfall(start, effects, end) {
  let running = start;
  return [['Starting value', start], ...effects.map(([label, delta]) => {
    const previous = running;
    running += delta;
    return [label, delta, previous];
  }), ['Ending value', end]];
}

const ratioText = value => value == null ? 'N/A' : `${fmt(value * 100, 2)}%`;
const moneyText = value => value == null ? 'N/A' : money(value);
const decimal = (key, title, digits = 1) => ({key, title, numeric: true, format: v => v == null ? 'N/A' : fmt(v,digits)});
const ratioColumn = (key, title) => ({key, title, numeric: true, format: ratioText});
const cashColumn = (key, title) => ({key, title, numeric: true, format: moneyText});

Object.assign(decisionState.defaults,{minimum:'100',avoidance:'15',cost:'10',previous:'2026-08',comparison:'2026-09'});
let marginCosts;
function loadDecisionData(payload) {
  marginCosts = new Map(unpack(payload.costs).map(r => [analysisCore.costKey(r),r]));
}

function marginProfit(rows) {
  const f = analysisCore.finance(rows,marginCosts);
  const effects = [['Discounts',-f.discount],['Refunds',-f.refund],['Cost of goods',-f.cogs],
    ['Recovered inventory',f.recovery],['Fulfilment',-f.fulfilment],['Payment fees',-f.fee],['Reverse logistics',-f.reverse]];
  const months = [...new Set(orders.map(r => r.month))].sort().map(m => [m,m]);
  const previous=decisionState.value('previous'), comparison=decisionState.value('comparison');
  const matching = (month) => orders.filter(r => r.month === month &&
    ['category','channel','region'].every(key => !selection[key] || r[key] === selection[key]));
  let period = `<div class="decision-controls">${decisionSelect('previous','Baseline month',months)}${decisionSelect('comparison','Comparison month',months)}</div>`;
  if (previous < comparison && months.some(([id]) => id === previous) && months.some(([id]) => id === comparison)) {
    const left=matching(previous),right=matching(comparison);
    const a=analysisCore.finance(left,marginCosts),b=analysisCore.finance(right,marginCosts);
    const loss=analysisCore.lossBridge(left,right);
    period += simpleTable(['Metric',previous,comparison,'Change'],[
      ['Orders',fmt(left.length),fmt(right.length),fmt(right.length-left.length)],
      ['Net sales',money(a.sales),money(b.sales),money(b.sales-a.sales)],
      ['Contribution',money(a.contribution),money(b.contribution),money(b.contribution-a.contribution)],
      ['Contribution per order',moneyText(left.length ? a.contribution/left.length : null),moneyText(right.length ? b.contribution/right.length : null),
        moneyText(left.length && right.length ? b.contribution/right.length-a.contribution/left.length : null)],
      ['Negative orders',fmt(a.negative),fmt(b.negative),fmt(loss.change)]]);
    period += simpleTable(['Change in negative orders','Order equivalents'],[
      ['Order volume',fmt(loss.volume,1)],['Negative-order rate',fmt(loss.rate,1)],['No baseline population',fmt(loss.newPopulation,1)],['Net change',fmt(loss.change)]]);
  } else period += '<p class="empty">Choose a comparison month after the baseline month.</p>';
  const largest = [...effects].filter(([,amount]) => amount < 0).sort((a,b) => a[1]-b[1])[0];
  return note('What drives contribution',rows.length
    ? `${largest?.[0] || 'Variable costs'} ${largest ? 'is the largest deduction at '+money(-largest[1])+'. ' : ''}Contribution is ${money(f.contribution)} before marketing and fixed overhead.`
    : 'No orders match these filters. Reset to return to the full synthetic snapshot.')
    + kpis([['Net sales',money(f.sales),'After discounts and refunds'],['Contribution',money(f.contribution),'Before marketing'],
      ['Contribution margin',f.sales ? pct(f.contribution,f.sales) : 'N/A','Contribution / net sales'],
      ['Negative exposure',money(f.exposure),`${fmt(f.negative)} negative orders · ${pct(f.negative,rows.length)}`,'risk']])
    + panel('Unit economics waterfall',`Synthetic order data. Reconciliation residual: ${money(f.residual)}.`,
      rows.length ? decisionBridge(waterfall(f.gross,effects,f.contribution),money,'INR') : '<p class="empty">No orders to reconcile.</p>')
    + panel('Monthly comparison','Uses the selected category, channel and region. The dashboard month filter applies only to the waterfall above.',period);
}

function marginLeakage(rows) {
  const minimum = Number(decisionState.value('minimum'));
  const segments = analysisCore.segments(rows,minimum);
  const top = segments.filter(r => r.eligibility === 'Eligible').slice(0,5);
  const exposure=sum(rows,'exposure');
  let running=0;
  const curve=segments.map((r,i)=>[String(i+1),exposure ? (running+=r.exposure)/exposure*100 : 0]);
  return `<div class="decision-controls">${decisionSelect('minimum','Minimum mature orders',[[25,25],[50,50],[100,100],[250,250],[500,500]])}</div>`
    + note('Investigation priorities',top.length
      ? `The top ${top.length} eligible groups account for ${pct(sum(top,'exposure'),exposure)} of selected exposure. Start with ${esc(top[0].category)} in ${esc(top[0].region)} and review order evidence and return costs.`
      : 'No group meets the mature-order threshold. Lower the threshold or widen the filters.')
    + panel('Cumulative exposure by segment','Category/region segments ranked by negative exposure. Horizontal labels show the number of segments included.',
      lineChart(curve,v=>fmt(v,1)+'%','Segments','Cumulative negative exposure'))
    + dataTable(segments,[{key:'category',title:'Category'},{key:'region',title:'Region'},nc('orders','Orders'),nc('negative','Negative orders'),
      ratioColumn('negativeRate','Negative rate'),mc('exposure','Exposure'),ratioColumn('share','Exposure share'),mc('contribution','Contribution per order'),
      nc('mature','Mature orders'),ratioColumn('returnRate','Mature return rate'),ratioColumn('low','Wilson lower'),ratioColumn('high','Wilson upper'),
      cashColumn('returnCost','Return cost per mature order'),{key:'eligibility',title:'Sample'}],
      'Category and region scorecard','Sort by exposure or rate. Return intervals use a complete 30-day window. The source does not record return reasons.','exposure')
    + panel('Observed return costs','Distribution among mature orders with a positive return cost. The analysis uses the selected month, category, channel and region.',
      simpleTable(['Cost per order','Mature orders'],[[0,10000],[10000,25000],[25000,50000],[50000,100000],[100000,Infinity]].map(([low,high]) =>
        [high===Infinity ? `${money(low)} and above` : `Under ${money(high)}${low ? `, from ${money(low)}` : ''}`,
          fmt(rows.filter(r=>r.mature && r.scenario_base>0 && r.scenario_base>=low && r.scenario_base<high).length)])))
    + panel('Inspect the underlying orders','Category, region, channel and month filters carry through to order evidence.',
      `<a class="inline-link" href="?${esc(new URLSearchParams({view:'orders',...selection}).toString())}">Open filtered order evidence</a>`);
}

function marginScenario(rows) {
  const avoidance=Number(decisionState.value('avoidance')), cost=Number(decisionState.value('cost'));
  const valid = Number.isInteger(avoidance) && avoidance >= 0 && avoidance <= 100 &&
    Number.isFinite(cost) && cost >= 0 && cost <= 1000000;
  const controls = `<div class="decision-controls"><label>Return cost avoided (%)<input data-decision="avoidance" type="number" min="0" max="100" step="1" value="${esc(avoidance)}"></label>
    <label>Intervention cost per mature order (INR)<input data-decision="cost" type="number" min="0" max="1000000" step=".01" value="${esc(cost)}"></label></div>`;
  const s=valid ? analysisCore.scenario(rows,avoidance,Math.round(cost*100)) : null;
  if (!s) return controls + note('Check the assumptions','Use an integer percentage between 0 and 100 and a nonnegative intervention cost.','risk');
  return controls + note('Fixed-demand scenario',s.mature
    ? `This hypothetical calculation charges the intervention to all ${fmt(s.mature)} mature orders. Selected return cost base: ${money(s.base)}.`
    : 'No mature orders match the filters. Widen the selection to estimate a break-even cost.')
    + kpis([['Gross benefit',money(s.gross),'Assumed avoided return cost'],['Intervention cost',money(s.investment),'Charged to all mature orders'],
      ['Net benefit',money(s.net),'Hypothetical scenario'],['Break-even cost',moneyText(s.breakEven),'Per mature order']])
    + panel('Cost sensitivity','Net benefit in INR across avoidance rates and intervention costs. Order volume and other costs stay fixed.',
      s.mature ? simpleTable(['Avoidance',...([0,10,25,50].map(v => money(v*100)))],
        [0,5,10,15,25,50,75,100].map(rate => [`${rate}%`,...[0,10,25,50].map(v=>money(analysisCore.scenario(rows,rate,v*100).net))]))
        : '<p class="empty">The selected population has no mature orders.</p>');
}

function decisionView(view,rows) {
  if (view === 'profit-rca') return marginProfit(rows);
  if (view === 'leakage') return marginLeakage(rows);
  if (view === 'scenario') return marginScenario(rows);
  return null;
}
