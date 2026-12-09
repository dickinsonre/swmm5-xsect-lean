/-
  Findings 23 and 24 (EPA SWMM 5.2.4).

  23. rdii.c tags each rain block with the month of the RDII step that
      reads it, not the month of the gage date the rain fell on:
        1182  month = datetime_monthOfYear(currentDate) - 1;
        1219  UHGroup[j].uh[k].pastMonth[i] = (char)month;
      When the rain catches up across a month boundary, the last blocks of
      the old month get the new month's R.  With R = 0.10 in January and
      0.05 in February, 8 mm/h from 23:00 to 01:00 in 15-minute blocks, and
      one January block caught up in the February step, the made volume is
      11/12 of the hand volume (engine: 550 of 600 m3, 0.9167).

  24. A CLOCKTIME premise compares the time of day in [0, 86400) with the
      rule value inside a window of half a step (controls.c timeEq).  The
      window does not wrap, so for a rule at 00:00:00 a step just before
      midnight never matches; only steps landing in [0, h/2) can fire.
      With a 7 s step at clock 86398 then 5, neither fires.
-/
import SwmmDynwave.Controls

namespace SwmmDynwave.MonthClock

/-- RDII made depth: each rain block (month tag, depth) times that month's R. -/
def made (R : Nat → Rat) (blocks : List (Nat × Rat)) : Rat :=
  (blocks.map fun b => R b.1 * b.2).sum

def Rdeck : Nat → Rat
  | 1 => 1/10
  | 2 => 1/20
  | _ => 0

/-- Blocks tagged with the gage date: four January, four February, 2 mm each. -/
def gageTagged : List (Nat × Rat) :=
  [(1,2),(1,2),(1,2),(1,2),(2,2),(2,2),(2,2),(2,2)]

/-- Blocks as rdii.c tags them: the last January block read in a February step. -/
def stepTagged : List (Nat × Rat) :=
  [(1,2),(1,2),(1,2),(2,2),(2,2),(2,2),(2,2),(2,2)]

theorem hand_depth : made Rdeck gageTagged = 6/5 := by decide +kernel
theorem stock_depth : made Rdeck stepTagged = 11/10 := by decide +kernel
theorem month_tag_ratio : made Rdeck stepTagged / made Rdeck gageTagged = 11/12 := by
  decide +kernel

/-- Tagging by the gage month never matters when one R applies to every month. -/
theorem month_tag_harmless (r : Rat) (blocks tags : List (Nat × Rat))
    (h : blocks.map Prod.snd = tags.map Prod.snd) :
    made (fun _ => r) blocks = made (fun _ => r) tags := by
  unfold made
  have hb : (blocks.map fun b => r * b.2) = (blocks.map Prod.snd).map (r * ·) := by
    simp [List.map_map, Function.comp_def]
  have ht : (tags.map fun b => r * b.2) = (tags.map Prod.snd).map (r * ·) := by
    simp [List.map_map, Function.comp_def]
  rw [hb, ht, h]

/-- Finding 24: no time of day before midnight matches a 00:00:00 rule
    unless it lies within h/2 of 0, which a value in [h/2, 86400) never does. -/
theorem clock_before_midnight_never (c h : Rat) (hc : h / 2 ≤ c) :
    timeEq c 0 (h / 2) = false := by
  unfold timeEq
  simp only [decide_eq_false_iff_not]
  grind

theorem clock_7s_example :
    timeEq 86398 0 (7/2) = false ∧ timeEq 5 0 (7/2) = false := by
  decide +kernel

/-- A wrapped comparison (distance measured round the day) catches 86398. -/
def timeEqWrap (lhs rhs halfStep : Rat) : Bool :=
  timeEq lhs rhs halfStep || timeEq (lhs - 86400) rhs halfStep

theorem clock_7s_wrapped : timeEqWrap 86398 0 (7/2) = true := by decide +kernel

end SwmmDynwave.MonthClock
