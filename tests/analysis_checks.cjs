const assert = require('node:assert/strict');
const core = require('../web/analysis-core.js');
const unpack = ({columns, rows}) => rows.map(r => Object.fromEntries(columns.map((c, i) => [c, r[i]])));
const orders = unpack(require('../web/data.json').orders);
const groups = unpack(require('../web/analysis-data.json').costs);
const costs = new Map(groups.map(r => [core.costKey(r), r]));
assert.equal(orders.length, 30000);
assert.equal(costs.size, groups.length);
const all = core.finance(orders, costs);
assert.deepEqual([all.sales, all.contribution, all.exposure, all.negative, all.residual],
  [14262289300, 6130249737, 469991163, 4159, 0]);
for (const dimensions of [['month'], ['category'], ['channel'], ['region'], ['month', 'category', 'channel', 'region']]) {
  const selections = new Map();
  for (const r of orders) {
    const key = JSON.stringify(dimensions.map(k => r[k]));
    if (!selections.has(key)) selections.set(key, []);
    selections.get(key).push(r);
  }
  for (const rows of selections.values()) {
    const result = core.finance(rows, costs);
    assert.equal(result.residual, 0);
    assert.equal(result.salesResidual, 0);
  }
}
const top = core.segments(orders, 100).filter(r => r.eligibility === 'Eligible').slice(0, 5);
assert.equal((top.reduce((n, r) => n + r.share, 0) * 100).toFixed(2), '44.97');
const s = core.scenario(orders, 15, 1000);
assert.deepEqual([s.mature, s.base, s.gross, s.investment, s.net], [26301, 1232777736, 184916660, 26301000, 158615660]);
assert.equal((s.breakEven / 100).toFixed(2), '70.31');
assert.equal(core.scenario(orders, 0, 1000).net, -26301000);
assert.equal(core.scenario(orders, 0, 0).net, 0);
assert.equal(core.scenario([{mature: 0, scenario_base: 200}], 15, 1000).breakEven, null);
assert.deepEqual(core.wilson(0, 0), [null, null]);
assert.equal(core.finance([], costs).residual, 0);
console.log('Margin decision checks passed');
