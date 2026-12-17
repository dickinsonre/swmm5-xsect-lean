# EPA SWMM 5.2.4 with the 25 default fixes, for Windows (x64)

`swmm5.dll` and `runswmm.exe` are EPA SWMM 5.2.4 (tag v5.2.4) with the 25 patches in
`../patches/` applied, cross-compiled with zig 0.13.0 (`-target x86_64-windows-gnu -O2`,
no OpenMP, so routing runs on one thread). They need Windows 10 or 11 (the Universal C
Runtime). Built 17 December 2026; not yet run on a Windows machine by the author.

## Use

- **Command line:** `runswmm.exe model.inp model.rpt model.out`
- **In the EPA SWMM 5.2.4 GUI:** copy the GUI's own `swmm5.dll` somewhere safe, then put
  this `swmm5.dll` in the GUI's install folder in its place. The GUI then runs the fixed
  engine. Put the original back to return to stock.

## What is fixed

Findings 5, 6 (pump caps), 8, 9, 12, 14, 16, 17, 18, 19, 23, 28, 29, 31, 32, 33, 34, 35,
36, 37, 38 and 39, Caleb Buahin's IO-34, and USEPA #140 and #242. On 3,052 corpus models the
series makes 169 continuity errors better and 12 worse, each of the 12 explained
(`../engine/corpus/WIDER.md`).

## What is not fixed here

- Findings with no patch: 1, 2, 3, 7, 10, 11, 13, 15, 20, 21, 22, 24, 25, 26, 27 and 30
  (finding 4 is a Linux build matter).
- The two experimental fixes are left out: proportional pump sharing (finding 6) and the
  outfall-end booking (finding 40). See `../patches/README.md` for why.

USEPA issues filed from this work: #249, #250, #251, #252, and a comment on #235.

AI use: Claude (Anthropic) wrote the patches, built these files and wrote this readme.
Bob Dickinson is responsible for what is published.
