// swmm-wasi-engine.js — runs an EPA SWMM 5.2.4 WASI build (stock or with the 21 test fixes)
// in a browser or Web Worker, with an in-memory file system. One fresh instance per run.
//
//   const eng = await SwmmWasi.load('swmm524_fixed.wasm');      // or an ArrayBuffer
//   const r = eng.run(inpText, { 'rain.dat': text });            // extra files optional
//   r.code (SWMM error code), r.rpt (text), r.out (Uint8Array, classic .out format), r.console
//
// WASI shim: @bjorn3/browser_wasi_shim (MIT OR Apache-2.0), bundled in.
import { WASI, File, OpenFile, ConsoleStdout, PreopenDirectory } from '@bjorn3/browser_wasi_shim';

const enc = new TextEncoder(), dec = new TextDecoder();

async function load(source) {
  const bytes = source instanceof ArrayBuffer || ArrayBuffer.isView(source)
    ? source : await (await fetch(source)).arrayBuffer();
  const module = await WebAssembly.compile(bytes);
  return {
    module,
    run(inpText, extraFiles = {}) {
      const files = new Map();
      files.set('model.inp', new File(enc.encode(inpText)));
      for (const [name, data] of Object.entries(extraFiles))
        files.set(name, new File(typeof data === 'string' ? enc.encode(data) : data));
      const root = new PreopenDirectory('/', files);
      let consoleText = '';
      const fds = [new OpenFile(new File([])),
        ConsoleStdout.lineBuffered(l => { consoleText += l + '\n'; }),
        ConsoleStdout.lineBuffered(l => { consoleText += l + '\n'; }), root];
      const wasi = new WASI(['swmm', '/model.inp', '/model.rpt', '/model.out'], [], fds, { debug: false });
      const inst = new WebAssembly.Instance(module, { wasi_snapshot_preview1: wasi.wasiImport });
      let code;
      try { code = wasi.start(inst); } catch (e) { code = -1; consoleText += String(e) + '\n'; }
      const get = n => root.dir.contents.get(n);
      const rpt = get('model.rpt'), out = get('model.out');
      return { code, console: consoleText, rpt: rpt ? dec.decode(rpt.data) : '', out: out ? new Uint8Array(out.data) : new Uint8Array() };
    }
  };
}
const SwmmWasi = { load };
if (typeof self !== 'undefined') self.SwmmWasi = SwmmWasi;
export default SwmmWasi;
