/* Output-stationary 4 × 4 array. Every edge reads the previous register bank. */
(() => {
  'use strict';
  const N = 4;
  const grid = make => Array.from({length: N}, (_, i) =>
    Array.from({length: N}, (_, j) => make(i, j)));

  function shape(matrix, name) {
    if (!Array.isArray(matrix) || matrix.length < 1 || matrix.length > N ||
        !Array.isArray(matrix[0]) || matrix[0].length < 1 || matrix[0].length > N)
      throw new Error(name + ' 的行数和列数都须为 1～4');
    const cols = matrix[0].length;
    for (const row of matrix) {
      if (!Array.isArray(row) || row.length !== cols)
        throw new Error(name + ' 各行的元素数须相同');
      if (!row.every(v => Number.isInteger(v) && v >= 0 && v <= 255))
        throw new Error(name + ' 只接受 0～255 的整数');
    }
    return [matrix.length, cols];
  }

  function create(inputA, inputB) {
    const [m, k] = shape(inputA, 'A');
    const [rowsB, n] = shape(inputB, 'B');
    if (k !== rowsB) throw new Error('A 的列数必须等于 B 的行数');
    const A = grid((i, j) => inputA[i]?.[j] ?? 0);
    const B = grid((i, j) => inputB[i]?.[j] ?? 0);
    const idle = () => ({a:null, b:null, k:null, product:null, prev:0, sum:0, count:0});
    let registers = grid(() => ({east:null, south:null}));
    let cells = grid(idle);
    let macTotal = 0;
    const emptyEdge = () => Array(N).fill(null);
    const frames = [{t:0, left:emptyEdge(), top:emptyEdge(), cells, active:0, macTotal}];
    for (let t = 1; t <= 10; t++) {
      const inject = (lane, get) => {
        const index = t - 1 - lane;
        return index >= 0 && index < N ? {k:index, value:get(index)} : null;
      };
      const left = Array.from({length:N}, (_, i) => inject(i, s => A[i][s]));
      const top = Array.from({length:N}, (_, j) => inject(j, s => B[s][j]));
      const nextRegisters = grid((i, j) => ({
        east:j === 0 ? left[i] : registers[i][j - 1].east,
        south:i === 0 ? top[j] : registers[i - 1][j].south
      }));
      let active = 0;
      cells = grid((i, j) => {
        const {east, south} = nextRegisters[i][j];
        const {sum:prev, count} = cells[i][j];
        if (!east && !south) return {...idle(), prev, sum:prev, count};
        if (!east || !south || east.k !== south.k)
          throw new Error('PE 输入不同步');
        const product = east.value * south.value;
        active++;
        return {a:east.value, b:south.value, k:east.k, product, prev, sum:prev + product, count:count + 1};
      });
      registers = nextRegisters;
      macTotal += active;
      frames.push({t, left:left.map(x => x?.value ?? null), top:top.map(x => x?.value ?? null),
        cells, active, macTotal});
    }
    const committed = grid((i,j) => ({...idle(), prev:cells[i][j].sum,
      sum:cells[i][j].sum, count:cells[i][j].count}));
    frames.push({t:11, left:emptyEdge(), top:emptyEdge(), cells:committed, active:0, macTotal});
    return {m,k,n,A,B,frames};
  }
  globalThis.PulseArray = Object.freeze({create});
})();
