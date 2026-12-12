/-
  Finding 35 (EPA SWMM 5.2.4 xsect.c xsect_setParams, HORIZ_ELLIPSE custom size;
  USEPA issue #144). For a horizontal ellipse given by its axes rather than a
  standard size code:
        xsect->aFull = 1.2692 * xsect->yFull * xsect->yFull;
        xsect->rFull = 0.3061 * xsect->yFull;
  The width the user entered is stored in wMax but takes no part in the full
  area or hydraulic radius. VERT_ELLIPSE (xsect.c 600-601) is the same with the
  roles swapped: aFull = 1.2692 * wMax * wMax, so the height takes no part.
  The test fix is the one USEPA #144 proposes. The test fix uses aFull = 0.8117·H·W, which equals
  the old value at W/H = 1.2692/0.8117 (≈ 1.5636, the proportion of the standard
  sizes).
-/
namespace SwmmDynwave.EllipseCustom

def aFullStock (h _w : Rat) : Rat := 12692/10000 * h * h
def aFullFix (h w : Rat) : Rat := 8117/10000 * h * w

/-- Stock: the full area does not depend on the width. -/
theorem stock_ignores_width (h w1 w2 : Rat) : aFullStock h w1 = aFullStock h w2 := rfl

/-- Fix: at the standard proportion W = (1.2692/0.8117)·H it gives the stock value. -/
theorem fix_agrees_at_standard (h : Rat) : aFullFix h (12692/8117 * h) = aFullStock h (12692/8117 * h) := by
  unfold aFullFix aFullStock
  have e : (8117/10000 : Rat) * (12692/8117) = 12692/10000 := by decide +kernel
  grind

/-- Fix: doubling the width doubles the full area. -/
theorem fix_scales (h w : Rat) : aFullFix h (2 * w) = 2 * aFullFix h w := by
  unfold aFullFix; grind

/-- The SI deck: H = 1 m, W = 2 m. Stock 1.2692 m2; the fix 1.6234 m2. -/
theorem deck_example : aFullStock 1 2 = 12692/10000 ∧ aFullFix 1 2 = 16234/10000 := by
  decide +kernel

end SwmmDynwave.EllipseCustom
