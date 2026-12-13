// node run_wasi.mjs <wasm> <dir> <inp> <rpt> <out>  (files relative to dir, which is mounted as /)
import { readFileSync } from 'node:fs';
import { WASI } from 'node:wasi';
const [wasmPath, dir, inp, rpt, out] = process.argv.slice(2);
const wasi = new WASI({ version: 'preview1', args: ['swmm', '/' + inp, '/' + rpt, '/' + out], preopens: { '/': dir }, returnOnExit: true });
const mod = await WebAssembly.compile(readFileSync(wasmPath));
const inst = await WebAssembly.instantiate(mod, wasi.getImportObject());
const rc = wasi.start(inst);
process.exit(rc);
