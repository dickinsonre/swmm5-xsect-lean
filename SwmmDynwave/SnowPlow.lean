/-
  Finding 29 (EPA SWMM 5.2.4, snow.c 436-446, snow_plowSnow).

  Snow plowed to another subcatchment m is added to m's pervious depth as
        f = snowpack->fArea[SNOW_PLOWABLE] / f;      // f was m's pervious fraction
        Subcatch[m].snowpack->wsnow[SNOW_PERV] += Snowmelt[k].sfrac[4] * exc * f;
  The depth ratio uses area fractions only. The volume that leaves is
  sfrac·exc·fPlow·A_j; the volume that arrives is sfrac·exc·fPlow·A_m.
-/
namespace SwmmDynwave.SnowPlow

/-- Volume leaving subcatchment j's plowable area. -/
def volOut (s exc fPlow aJ : Rat) : Rat := s * exc * fPlow * aJ
/-- Volume arriving on m's pervious area, as snow.c computes it. -/
def volIn (s exc fPlow fPervM aM : Rat) : Rat := s * exc * (fPlow / fPervM) * (fPervM * aM)

theorem plow_arrives (s exc fPlow fPervM aM : Rat) (h : fPervM ≠ 0) :
    volIn s exc fPlow fPervM aM = s * exc * fPlow * aM := by
  unfold volIn
  have hi : fPervM * fPervM⁻¹ = 1 := Rat.mul_inv_cancel _ h
  rw [Rat.div_def]; grind

/-- What is created is the moved volume times (A_m / A_j - 1): zero only for equal areas. -/
theorem plow_created (s exc fPlow fPervM aJ aM : Rat) (h : fPervM ≠ 0) :
    volIn s exc fPlow fPervM aM - volOut s exc fPlow aJ = s * exc * fPlow * (aM - aJ) := by
  rw [plow_arrives _ _ _ _ _ h]; unfold volOut; grind

/-- The deck: 0.3 of the plowed snow from a 5 ha subcatchment to a 20 ha one arrives four times over. -/
theorem plow_example : volIn (3/10) 1 1 (1/2) 20 = 4 * volOut (3/10) 1 1 5 := by decide +kernel

end SwmmDynwave.SnowPlow
