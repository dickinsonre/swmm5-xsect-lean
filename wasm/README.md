# EPA SWMM 5.2.4 in WebAssembly: stock and with the 25 test fixes

| File | What |
|---|---|
| `swmm524_stock.wasm` | EPA SWMM 5.2.4, unchanged, WASI build (661 KB) |
| `swmm524_fixed.wasm` | the same source with the 25 numbered patches in `patches/` (one experimental patch left out; see patches/README.md) (661 KB) |
| `swmm-wasi-engine.js` | browser/worker loader with an in-memory file system (bundles @bjorn3/browser_wasi_shim, MIT OR Apache-2.0) |
| `swmm524-stock-vs-fixed.html` | one-file page, both engines embedded: pick an .inp and see the report values side by side |
| `build.sh` | rebuilds both from a 5.2.4 tree (zig 0.13: `pip install ziglang==0.13.0`) |
| `run_wasi.mjs` | runs either .wasm under Node's WASI: `node run_wasi.mjs <wasm> <dir> <inp> <rpt> <out>` |

```js
const eng = await SwmmWasi.load('swmm524_fixed.wasm');        // fresh instance per run()
const r = eng.run(inpText, { 'rain.dat': rainText });          // other files the .inp names
// r.code (SWMM error code), r.rpt (report text), r.out (Uint8Array, classic .out layout)
```

**Checks.** 72 runs (36 corpus models × both engines) gave `.out` files byte-identical to the
native Linux builds with 17 patches; the page, run in headless Chromium, gives −220.034%
(stock) and −0.075% (fixed) on `extran7_type3_high_pump_rate.inp`, as the native corpus run
does. With 19 patches, 5 of 6 further decks (the finding 37 deck, swale decks, OWA EXTRAN
decks) are byte-identical, and with 21 patches 4 of 4 (a slot deck, a storage test deck, a
Green-Ampt LID deck and the finding 37 deck). With 23 patches, 4 of 4 again (EXAM2_WITH_Fixed_Stage,
vsp_pump_si_units, the finding 38 water-at-rest deck, the storage test deck). With 25 patches, 3 of 4 (the finding 39 deck,
IO-34_modulated, vsp_pump_si_units); EPA's High_Low_Flow, 59% of its steps not converging,
differs in 14 stored values for both stock and fixed builds and gives the same continuity
(−0.247% fixed). Identity is not guaranteed: WebAssembly's math library can round
the last bit differently from glibc, and on a deck whose steps do not all converge that can
grow. On XPSWMM/2E-v1 (1.81% of steps not converging) stock gives −23.602% native and
−23.605% in WebAssembly, and the fixed engine −0.555% and −0.557%.

**Why WASI and not Emscripten.** The Emscripten SDK could not be downloaded in the build
session (its toolchain host refused the request). zig's `wasm32-wasi` target builds the
same C. Three things needed stand-ins (`wasi_compat.c`): `mkstemp` and `realpath` do not
exist in WASI, and `ctime` traps, so the "Analysis begun on" lines are written in UTC.

**Emscripten build, if you prefer your existing app contract** (`createSwmmModule`, MEMFS):
apply the series, then the usual one command.

```bash
sh patches/apply_and_test.sh <5.2.4 tree> /tmp/build     # patches src/solver in place
export EM_CACHE=/tmp/emcache
emcc <5.2.4 tree>/src/solver/*.c -I <5.2.4 tree>/src/solver -I <5.2.4 tree>/src/solver/include -O2 \
  -s MODULARIZE=1 -s EXPORT_NAME=createSwmmFixedModule -s ENVIRONMENT=web,worker \
  -s ALLOW_MEMORY_GROWTH=1 \
  -s EXPORTED_FUNCTIONS='["_swmm_run","_swmm_open","_swmm_start","_swmm_step","_swmm_end","_swmm_report","_swmm_close","_swmm_getError","_swmm_getVersion","_swmm_getMassBalErr","_malloc","_free"]' \
  -s EXPORTED_RUNTIME_METHODS='["FS","ccall","cwrap","getValue","UTF8ToString","stringToUTF8"]' \
  -o swmm5_fixed.js
```

AI use: Claude (Anthropic) wrote the patches, the build, the loader and the page. Bob
Dickinson is responsible for what is published.
