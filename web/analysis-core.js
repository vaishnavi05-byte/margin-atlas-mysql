const analysisCore = (() => {
  const costs = ['gross', 'discount', 'refund', 'cogs', 'recovery', 'fulfilment', 'fee', 'reverse'];
  const total = (rows, key) => rows.reduce((n, r) => n + r[key], 0);

  const costKey = r => JSON.stringify([r.month,r.category,r.channel,r.region]);

  function finance(rows, costsBySegment) {
    const values = Object.fromEntries(costs.map(key => [key, 0]));
    for (const segment of new Set(rows.map(costKey))) {
      const component = costsBySegment.get(segment);
      for (const key of costs) values[key] += component[key];
    }
    const sales = values.gross - values.discount - values.refund;
    const contribution = sales - values.cogs + values.recovery - values.fulfilment - values.fee - values.reverse;
    return {...values, sales, contribution, residual: contribution - total(rows, 'contribution'),
      salesResidual: sales - total(rows, 'sales'),
      exposure: total(rows, 'exposure'), negative: rows.filter(r => r.contribution < 0).length};
  }

  function scenario(rows, avoidance, cost) {
    const mature = rows.filter(r => r.mature);
    const base = total(mature, 'scenario_base');
    const gross = Math.round(base * avoidance / 100);
    const investment = mature.length * cost;
    return {mature: mature.length, base, gross, investment, net: gross - investment,
      breakEven: mature.length ? gross / mature.length : null};
  }

  function wilson(success, n) {
    if (!n) return [null, null];
    const z = 1.959963984540054, p = success / n, d = 1 + z * z / n;
    const mid = (p + z * z / (2 * n)) / d;
    const delta = z * Math.sqrt((p * (1 - p) + z * z / (4 * n)) / n) / d;
    return [Math.max(0, mid - delta), Math.min(1, mid + delta)];
  }

  function segments(rows, minimum) {
    const groups = new Map(), exposure = total(rows, 'exposure');
    for (const row of rows) {
      const key = JSON.stringify([row.category, row.region]);
      if (!groups.has(key)) groups.set(key, []);
      groups.get(key).push(row);
    }
    return [...groups.values()].map(r => {
      const mature = r.filter(x => x.mature), returns = total(mature, 'returned');
      const losses = r.filter(x => x.contribution < 0).length, loss = total(r, 'exposure');
      const [low, high] = wilson(returns, mature.length);
      return {category: r[0].category, region: r[0].region, orders: r.length, negative: losses,
        negativeRate: losses / r.length, exposure: loss, share: exposure ? loss / exposure : null,
        contribution: total(r, 'contribution') / r.length, mature: mature.length,
        returnRate: mature.length ? returns / mature.length : null, low, high,
        returnCost: mature.length ? total(mature, 'scenario_base') / mature.length : null,
        eligibility: mature.length >= minimum ? 'Eligible' : 'Small sample'};
    }).sort((a, b) => b.exposure - a.exposure);
  }

  function lossBridge(base, next) {
    const left = base.filter(r => r.contribution < 0).length;
    const right = next.filter(r => r.contribution < 0).length;
    if (!base.length) return {volume: 0, rate: 0, newPopulation: right, change: right};
    const volume = (next.length - base.length) * left / base.length;
    return {volume, rate: right - left - volume, newPopulation: 0, change: right - left};
  }
  return {finance, costKey, scenario, segments, wilson, lossBridge};
})();
if (typeof module !== 'undefined') module.exports = analysisCore;
