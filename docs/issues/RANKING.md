# Which findings to send upstream, in order

Nothing here has been posted. Ranked by what a maintainer needs to act: how much damage the
fault does, how strong the evidence is (Lean proof, SI test deck, corpus counts), how small and
safe the fix is, and whether OpenSWMM 6 has it too. Drafts are in this folder; each ends with
the AI-use line.

## Send first

| Rank | Finding | Draft | Why first | Fix | SWMM6 |
|---|---|---|---|---|---|
| 1 | bug_fixes washoff regression | Filed as USEPA #249 (17 Dec 2026), from `bugfixes-washoff-regression.md` | Unreleased: it is cheapest to fix before the branch ships. 681.685 kg of washoff on 5.2.4, 0.000 kg on bug_fixes | One comparison back (`buildup == 0.0`) | — |
| 2 | 37, Type 1 pump on a zero-volume junction | Filed as USEPA #250 (17 Dec 2026), from `pump1-empty-wetwell.md` | Creates water at the pump; 65 corpus errors better, −400.510% → −0.176% on the SI deck | One line, same flow as stock whenever the well has a volume | Already correct |
| 3 | 38, starting conduit volume | Filed as USEPA #252 (17 Dec 2026), from `start-volume.md` | 75 corpus errors better; −99.965% → 0.000% on an OWA deck; the fixed start equals the solver's own first step | One function and one call | Carried |
| 4 | 6, pump caps ignore water already leaving | Filed as USEPA #251 (17 Dec 2026), from `pump-caps-outflow.md` | Two pumps on one wet well pump twice the inflow (−99.951%); 8 corpus errors better | Two lines | Carried |
| 5 | 39 (= Caleb's NUM-09), outlet-only junction frozen; with IO-34 | Commented on USEPA #235 (17 Dec 2026); Caleb's review has the write-up and the 5.3.0/6.0.0 fixes | EPA's own High_Low_Flow example +5.848% → −0.751% | One condition | Carried |

## Send next

| Rank | Finding | Draft | Note |
|---|---|---|---|
| 6 | 28, kinematic wave above full flow | `kinwave-capacity-double-count.md` | One line; about −2% on its KW test decks once a conduit reaches capacity |
| 7 | 32, Type 3 pump curve rising with head | `pump3-rising-curve-dqdh.md` | −220.034% → −0.106% on an OWA test deck |
| 8 | 33, swale outflow not tied to storage | `swale-outflow-balance.md` | −693% → −18% on the EPA LID SI example; −203% → −0.05% at a 5 minute wet step |
| 9 | 34, hotstart groundwater | `hotstart-groundwater-flow.md` | One line; SWMM6 carries it on the legacy .hsf path |
| 10 | 31, on-sag inlet under dynamic wave | `onsag-inlet-dw-limit.md` | Captures water that is not there |
| 11 | 14, mitered culvert slope term | `mitered-culvert-slope-term.md` | Ten times HDS-5's correction |
| 12 | 29, snow plowed to another subcatchment | `snow-plow-to-subcatchment-area.md` | Medium |

## New, needs a decision first

| Finding | Note |
|---|---|
| 40, outfall stage moves booked conduit water | Large (−1,391% on a test deck, +12% on OWA's EXAM2 with a tide) and carried by SWMM6; the tested fix changes only bookkeeping, so it is a design question for USEPA and Caleb rather than a one-line bug. Draft: `outfall-end-volume.md`, written as a discussion rather than a bug |

## Comment on an existing USEPA issue instead of opening a new one

| Issue | What to add |
|---|---|
| #144 (custom ellipse, finding 35) | Fixed on bug_fixes and dev-elliptical_pipes, not on develop or in a release |
| #206 (curve number, finding 36) | SI deck and the one-line fix; OpenSWMM 6 already fixed |
| #242 (ponded capture node) | Fixed only on the unmerged inlet_improvement branch |
| #247 (SLOT with VARIABLE_STEP) | The deck fails to converge on 84% of steps; its continuity moves 10 points with a 1% step change |

## Hold

Findings 3, 7, 18, 26 and 27 are low impact; 1, 2 and 5 are better sent as one cross-section
note with the Lean proofs; 9's effect in the corpus is a median 0.001 points (send with its pond
deck, where it is 24%, or not at all). Finding 4 is a build note.

## A choice for Bob

The latest EPA release is still 5.2.4, while OpenSWMM 6 (Caleb Buahin) is in active development. Findings
37 and the hotstart .hsf path are already handled or half handled in SWMM6; 6, 28, 32, 33 and 38
are carried. Sending the carried ones to the OpenSWMM tracker as well, or first, may get them
fixed sooner.
