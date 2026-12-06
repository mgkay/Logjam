# =============================================================================
# Transportation Economics
# =============================================================================

# shtr's example truck is Lecture 3.3's carrier, priced over 532 mi.
"""
    Logjam.shtr

The `sh` and `tr` contract: the fields of a shipment `sh` and of a truck `tr`, which the transport and the
routing functions share. The value lists the fields of each, `shtr.sh` and `shtr.tr`; this docstring is the
contract, and `?Logjam.shtr` shows it.

`sh` is one shipment, a `NamedTuple` or a `DataFrameRow`, or a table of shipments, a `DataFrame` with one row for
each shipment; `tr` is one truck, a `NamedTuple` (or a `DataFrameRow`). They are one abstraction across the two
modules: a routing `sh` may carry only `b` and `e`, a transport `sh` the economic fields, and a row with all of
them works in both, because each function reads only its own fields. The fields
both modules read (`Kwt`, `Kcu`, `s`, `d`) are the same quantities in both, so `sh` and `tr` are not renamed by
module.

# Row, column or table

- A function of **one shipment** takes `sh` as a row: `charge_tl(q, sh, tr)`, `charge_ltl(q, sh)`,
  `rate_ltl(q, sh)`, `maxpayld(sh, tr)`, `totlogcost(q, c, sh)` and `minTLC(sh, tr, ppi_ltl)`, each of which
  also takes the fields as scalars. Two of them also take the table, or its column, with one result for each
  row: `maxpayld(sh, tr)`, or `maxpayld(sh.s, tr)` on the densities alone, returns the vector of maximum
  payloads, and `minTLC(sh, tr, ppi_ltl)` returns the table with `qᵒ`, `TLCᵒ` and `isLTL` added.
  `charge_tl(d, tr)` and `mincharge_tl(tr)` take the truck alone.
- A function of **a set of shipments** takes `sh` as the table, one row for each shipment: `aggshmt(sh)`, which
  aggregates the rows into one, and, in routing, `rteTC(rte, sh, C, tr)`, `rte2loc(rte, sh, tr)`,
  `pairwisesavings(h, sh)`, `savings(h, sh)` and `sh2rte(sh, R)`, where a route is a vector of row numbers of
  `sh`.

# Read when present

A field a function reads is used when `sh` or `tr` has it. An absent field takes the default the function
documents: a `tr` without `Kwt`, `Kcu` or `maxTC` is an uncapacitated truck to
`rteTC`, which then returns the sum of the segment costs, and `charge_tl(d, tr)` derives `r` from `ppi` as the
scalar `charge_tl` does. A field with no default is required, and its absence is an error from the function
that reads it. A field a function does not read is ignored, so one row or table passes through the transport
and the routing calls without projection. Each method's docstring names the fields it reads.

# Fields of `sh`

| Field | Meaning | Read by |
|:--|:--|:--|
| `b`, `e` | begin (pickup) and end (delivery) location index | routing: `rte2loc`, `rteTC` |
| `f` | annual demand (ton/yr) | transport |
| `q` | shipment weight (ton) | `aggshmt` when there is no `f`; `rteTC`, against `Kwt` |
| `s` | density (lb/ft³) | transport; with `q`, `rteTC` against `Kcu` |
| `a` | inventory fraction, origin and destination (`α` in formulas) | transport |
| `v` | unit value (\\\$/ton) | transport |
| `h` | holding cost rate (1/yr) | transport |
| `d` | distance (mi) | transport |
| `tL`, `tU` | time to load, to unload | `rteTC(...; full = true)` |
| `tbmin`, `tbmax`, `temin`, `temax` | time windows of the pickup and the delivery | `rteTC(...; full = true)` |
| `avh` | demand-weighted mean of `a·v·h`, attached by `aggshmt` | `totlogcost`, `minTLC`, when present |
| `qmax` | maximum payload (ton), the column `maxpayld(sh, tr)` fills | none |
| `qᵒ`, `TLCᵒ`, `isLTL` | minimum-TLC size (ton), its TLC (\\\$/yr), whether LTL is selected, attached by `minTLC` | none |

# Fields of `tr`

| Field | Meaning | Read by |
|:--|:--|:--|
| `b`, `e` | depot begin and end location (default route ends) | routing: `rte2loc`, `rteTC` |
| `Kwt` | weight capacity (ton) | `maxpayld`, `charge_tl(q, sh, tr)`; `rteTC` checks each load mix |
| `Kcu` | cube capacity (ft³) | `maxpayld`, `charge_tl(q, sh, tr)`; `rteTC` checks each load mix |
| `maxTC` | maximum cost of a route | `rteTC`, which returns `Inf` for a dearer route |
| `r` | TL rate per loaded mile (\\\$/mi), at the index `ppi` | transport |
| `ppi` | TL Producer Price Index at the rate's date | `mincharge_tl(tr)` and the functions that call it |
| `tbmin`, `tbmax`, `temin`, `temax` | time windows at the depot | `rteTC(...; full = true)` |

The LTL index is a separate scalar at the call site (`ppi_ltl`, or `ppi =` in `charge_ltl`), since LTL and TL
are different carriers.

# Example

The fields of a truck, and one truck used by both modules: a carrier at the January 2018 TL index, priced over
532 mi by the transport functions and given a weight capacity that `rteTC` would check:

```jldoctest
tr = (r = 2.00*131.0/102.7, Kwt = 25, Kcu = 2750, ppi = 131.0)
(Logjam.shtr.tr, round(charge_tl(532, tr); digits = 2), maxpayld((s = 40/9,), tr))

# output

((:b, :e, :Kwt, :Kcu, :maxTC, :r, :ppi, :tbmin, :tbmax, :temin, :temax), 1357.2, 6.111111111111112)
```

# Extended help

Where a function documents a default for an absent field, the default is the scalar method's or, for the functions
ported from Matlog, Matlog's.
"""
const shtr = (sh = (:b, :e, :f, :q, :s, :a, :v, :h, :d, :tL, :tU, :tbmin, :tbmax, :temin, :temax, :avh,
                    :qmax, :qᵒ, :TLCᵒ, :isLTL),
              tr = (:b, :e, :Kwt, :Kcu, :maxTC, :r, :ppi, :tbmin, :tbmax, :temin, :temax))

# =============================================================================
# Rate Estimation
# =============================================================================

# B10: the domain of the LTL estimate (Kay & Warsing 2009; Freight Transport, Sec. 1.5.2), named once. `rate_ltl`
# clamps a weight and a distance up to the minimums and is Inf beyond the maximums or the cube; `qmax_ltl` is the
# smaller of the weight and cube bounds at a density; `mincharge_ltl` is undefined beyond the distance; `minTLC`
# searches LTL sizes from the minimum weight to `qmax_ltl`. Each keeps its literal's value and type (5.0 is a
# Float64, as `qmax_ltl` returned it; 37, 650 and 3354 are integers), so no result moves.
const _LTL_MIN_WEIGHT = 150/2000    # ton (150 lb)
const _LTL_MAX_WEIGHT = 5.0         # ton (10,000 lb)
const _LTL_MAX_CUBE = 650           # ft³, the cube-out limit
const _LTL_MIN_DIST = 37            # mi
const _LTL_MAX_DIST = 3354          # mi

# -----------------------------------------------------------------------------
# Entry checks (v0.3.3, CR 66). Each public method checks its own arguments at entry and refuses, with an
# `ErrorException` naming the function, an argument no reading of it admits; Logjam's own calls between these
# functions go to the unchecked bodies (`_rate_ltl`, `_charge_tl`, ...), so no condition is tested twice in one call.
# A check is a scalar comparison, or one pass over an array the body also passes over.
# -----------------------------------------------------------------------------

# the elements a check visits: the array itself, or the scalar as a one-tuple
_vals(x) = x isa Union{AbstractArray,Tuple} ? x : (x,)

# the predicates, each true of an admitted element; `NaN`, `missing` and a non-number fail every one of them
_p_fnn(e) = e isa Real && isfinite(e) && e >= 0       # a finite number, zero or more
_p_fpos(e) = e isa Real && isfinite(e) && e > 0       # a finite number above zero
_p_nn(e) = e isa Real && e >= 0                       # a number, zero or more; `Inf` is admitted
_p_pos(e) = e isa Real && e > 0                       # a number above zero; `Inf` is admitted
_p_fnn0(e) = e isa Real && isfinite(e) && e > -_TOL0  # a finite number, zero or more to the zero tolerance
_p_nn0(e) = e isa Real && e > -_TOL0                  # a number, zero or more to the zero tolerance; `Inf` admitted
_p_fin(e) = e isa Real && isfinite(e)                 # a finite number
_p_cnn(e) = e isa Real && e > -eps()                  # a number, zero or more to the band `_transportcost` reads as 0

function _chk(p, x, fn, nm, what)
    for e in _vals(x)
        p(e) || error("$fn: `$nm` must be $what (got $e).")
    end
    return nothing
end

# the argument that fails a capacity check, for the message: the first element of `K` that is not above zero
function _capshow(K)
    v = collect(_vals(K))
    i = findfirst(!_p_pos, v)
    return i === nothing ? (isempty(v) ? K : v[1]) : v[i]
end

# `Kwt` and `Kcu` are numbers above zero (`Inf` is no limit in that dimension)
function _chk_caps(fn, Kwt, Kcu)
    (all(_p_pos, _vals(Kwt)) && all(_p_pos, _vals(Kcu))) ||
        error("$fn: `Kwt` and `Kcu` must be positive (got $(_capshow(Kwt)) and $(_capshow(Kcu))).")
    return nothing
end

# the arguments broadcast together, as broadcasting admits (a row of weights against a column of distances runs)
function _chk_bcast(fn, names, args...)
    all(a -> a isa Number, args) && return nothing
    try
        Base.Broadcast.broadcast_shape(map(axes, args)...)
    catch err
        err isa DimensionMismatch || rethrow()
        error("$fn: $names must broadcast together (sizes $(join(map(size, args), ", "))).")
    end
    return nothing
end

# the first of `names` that `x` lacks as a property (a `NamedTuple` field or a `DataFrameRow` column), or `nothing`
function _nofield(x, names::Symbol...)
    for n in names
        hasproperty(x, n) || return n
    end
    return nothing
end

"""
    rate_ltl(q, s, d; ppi=104.2) -> Float64 or Vector{Float64}

Estimate LTL (less-than-truckload) transportation rate.

Uses nonlinear regression model fitted to industry tariff tables (CzarLite) covering
55,800 O-D pairs across the continental US. Returns Inf for out-of-bounds inputs.

# Arguments
- `q`: Shipment weight (tons). Clamped to minimum 0.075 tons (150 lb).
- `s`: Shipment density (lb/ft³).
- `d`: Shipment distance (miles). Clamp to minimum 37 miles.
- `ppi`: LTL Producer Price Index (default: 104.2, the 2004 baseline).

# Assumes
- Each weight `q` is a finite number, zero or more. Refused with an error otherwise (a negative weight, `NaN`
  or `Inf`).
- A weight under 0.075 ton (150 lb), zero included, is priced as 0.075 ton. Not checked: a stated meaning.
- A weight over 5 ton is outside the estimate. Reported: the rate is `Inf`.
- Each density `s` is a finite number above zero. Refused with an error otherwise.
- A shipment over 650 ft³ (`2000q/s`) is outside the estimate. Reported: the rate is `Inf`.
- Each distance `d` is a number, zero or more (`Inf` included). Refused with an error otherwise (a negative
  distance or `NaN`).
- A distance under 37 mi, zero included, is priced as 37 mi. Not checked: a stated meaning.
- A distance over 3,354 mi, `Inf` included, is outside the estimate. Reported: the rate is `Inf`.
- `ppi` is a finite number above zero. Refused with an error otherwise.
- `q`, `s` and `d` broadcast together. Refused with an error otherwise.
- `q` is in tons, `s` in lb/ft³, `d` in miles and `ppi` is the LTL index. Not checked: a unit is not in the number.

# Returns
- Rate in \\\$/ton-mile. Returns `Inf` if q > 5, d > 3354, or 2000q/s > 650.

# Formula
```
r_LTL = PPI_LTL × [(s²/8 + 14) / ((q^(1/7) × d^(15/29) - 7/2) × (s² + 2s + 14))]
```

# Valid Ranges
- q ∈ [0.075, 5] tons (150 lb to 10,000 lb)
- d ∈ [37, 3354] miles
- 2000q/s ≤ 650 ft³ (cube-out limit)

# Example
```julia
rate_ltl(0.5, 8.0, 250.0)  # 0.5 ton, 8 lb/ft³, 250 miles → ≈1.9906 \$/ton-mi
rate_ltl([0.5, 1.0], [8.0, 10.0], [250.0, 500.0])  # Vectorized
```

# References
- M.G. Kay (2023), Freight Transport (course notes), Section 1.5.2, Eq (1.5),
  NC State University
- Kay & Warsing (2009), "Estimating LTL rates using publicly available empirical
  data," Int. J. Logistics Research and Applications, 12(3):165–193
  doi:10.1080/13675560802392415
"""
function rate_ltl(q, s, d; ppi=104.2)
    _chk(_p_fnn, q, "rate_ltl", "q", "finite and non-negative")
    _chk(_p_fpos, s, "rate_ltl", "s", "finite and positive")
    _chk(_p_nn, d, "rate_ltl", "d", "non-negative")
    _chk(_p_fpos, ppi, "rate_ltl", "ppi", "finite and positive")
    _chk_bcast("rate_ltl", "`q`, `s` and `d`", q, s, d)
    return _rate_ltl(q, s, d; ppi=ppi)
end

# the body of `rate_ltl`, unchecked: `charge_ltl`'s own body calls it
function _rate_ltl(q, s, d; ppi=104.2)
    # Clamp to valid ranges
    q_safe = max.(q, _LTL_MIN_WEIGHT)
    d_safe = max.(d, _LTL_MIN_DIST)

    # Formula: r_LTL = ppi × [(s²/8 + 14) / ((q^1/7 × d^15/29 - 7/2)(s² + 2s + 14))]
    numerator = ppi .* (s.^2 ./ 8 .+ 14)
    denominator = (q_safe.^(1/7) .* d_safe.^(15/29) .- 7/2) .* (s.^2 .+ 2 .* s .+ 14)

    rate = numerator ./ denominator

    # Mark out-of-bounds as Inf
    invalid = (denominator .< eps()) .| (q .> _LTL_MAX_WEIGHT) .| (d .> _LTL_MAX_DIST) .| (2000 .* q ./ s .> _LTL_MAX_CUBE)
    rate = ifelse.(invalid, Inf, rate)

    return rate
end

"""
    rate_ltl(q, sh::Union{NamedTuple,DataFrameRow}; ppi=104.2) -> Float64 or Vector{Float64}

Struct-form overload of [`rate_ltl`](@ref). Reads `sh.s` and `sh.d` and calls the scalar form
`rate_ltl(q, sh.s, sh.d; ppi=ppi)`, whose conditions apply to the values. `sh` may be a `NamedTuple`
or `DataFrameRow`; `ppi` is the LTL Producer Price Index keyword (default 104.2). A `sh` without the field `s`
or `d` is refused with an error.
"""
function rate_ltl(q, sh::Union{NamedTuple, DataFrames.DataFrameRow}; ppi=104.2)
    _nofield(sh, :s, :d) === nothing || error("rate_ltl: `sh` must have the fields `s` and `d`.")
    return rate_ltl(q, sh.s, sh.d; ppi=ppi)
end

# the example below is the 40 lb, 9 ft³ product of Lecture 3.2, Example 1(e)
"""
    qmax_ltl(s) -> Float64 or Vector{Float64}

Largest shipment (tons) for which the LTL rate estimate is defined at density `s` (lb/ft³):
`min(5, 650·s/2000)`, the smaller of the 5-ton (10,000 lb) weight ceiling and the 650 ft³
cube-out limit ([`rate_ltl`](@ref) is `Inf` above either). It is the upper end of the search
[`minTLC`](@ref) makes over LTL shipment sizes, and the bound any search over
LTL sizes has to respect.

# Assumes
- Each density `s` is a finite number, zero or more. Refused with an error otherwise (a negative density, `NaN`
  or `Inf`).
- A zero density has a bound of 0: no LTL shipment. Not checked: a stated meaning.
- `s` is in lb/ft³. Not checked: a unit is not in the number.

# Example
A 40 lb, 9 ft³ product has a cube bound of 1.44 ton, and a dense product (40 lb/ft³) is held
to the 5-ton ceiling:

```jldoctest
(round(qmax_ltl(40/9); digits = 2), qmax_ltl(40.0))

# output

(1.44, 5.0)
```
"""
function qmax_ltl(s)
    _chk(_p_fnn, s, "qmax_ltl", "s", "finite and non-negative")
    return _qmax_ltl(s)
end

# the body of `qmax_ltl`, unchecked: `minTLC`'s body calls it
_qmax_ltl(s) = min.(_LTL_MAX_WEIGHT, _LTL_MAX_CUBE .* s ./ 2000)

"""
    mincharge_tl(; ppi=102.7) -> Float64

Calculate TL minimum charge (independent of distance).

Represents fixed costs of loading/unloading at origin and destination. The constant
45 is an empirically derived value reflecting terminal handling costs that do not vary
with distance, fitted from industry tariff data using methods similar to Kay & Warsing (2009).

# Arguments
- `ppi`: TL Producer Price Index (default: 102.7, 2004 baseline).

# Assumes
- `ppi` is a finite number above zero. Refused with an error otherwise.
- `ppi` is the TL index at the rate's date. Not checked: a unit is not in the number.

# Returns
- Minimum charge in dollars.

# Formula
```
MC_TL = (ppi/102.7) × 45
```

# Example
```julia
mincharge_tl()  # Uses default ppi=102.7 → 45.0
mincharge_tl(; ppi=108.6)  # 2005 rates → 47.6
```

# References
- M.G. Kay (2023), Freight Transport (course notes), Section 1.5.3, Eq (1.7),
  NC State University. Empirical derivation methodology: Kay & Warsing (2009),
  Int. J. Logistics Research and Applications, 12(3):165–193
"""
function mincharge_tl(; ppi=102.7)
    _chk(_p_fpos, ppi, "mincharge_tl", "ppi", "finite and positive")
    return _mincharge_tl(ppi)
end

# the body of `mincharge_tl`, unchecked: the charges and `minTLC`'s body call it
_mincharge_tl(ppi) = (ppi / 102.7) * 45

"""
    mincharge_tl(tr::Union{NamedTuple,DataFrameRow}) -> Float64

Struct-form overload of [`mincharge_tl`](@ref). Reads `tr.ppi` only and calls
`mincharge_tl(; ppi=tr.ppi)`, whose condition applies to its value. `tr.r` is not read; `tr` may be a `NamedTuple`
or `DataFrameRow` with a `ppi` field, and is refused with an error without one.
"""
function mincharge_tl(tr::Union{NamedTuple, DataFrames.DataFrameRow})
    hasproperty(tr, :ppi) || error("mincharge_tl: `tr` must have the field `ppi`.")
    return mincharge_tl(; ppi=tr.ppi)
end

"""
    mincharge_ltl(d::Real; ppi=104.2) -> Float64

Calculate LTL minimum charge.

The LTL minimum charge includes both a fixed terminal handling cost (45) and a
distance-dependent component that accounts for the shipment being loaded/unloaded
at multiple terminals along its route. The parameters (28/19 exponent, 1625 divisor)
were empirically fitted from industry tariff data using nonlinear regression methods
similar to those described in Kay & Warsing (2009).

# Arguments
- `d`: Distance (miles).
- `ppi`: LTL Producer Price Index (default: 104.2, 2004 baseline).

# Assumes
- `d` is at most 3,354 mi, the range of the LTL estimate (`Inf` included in the refusal). Refused with an
  error otherwise.
- `d` is a number, zero or more. Refused with an error otherwise (a negative distance or `NaN`).
- A zero distance has no minimum charge: the result is 0.0. Not checked: a stated meaning.
- `ppi` is a finite number above zero. Refused with an error otherwise.
- `d` is in miles and `ppi` is the LTL index. Not checked: a unit is not in the number.

# Returns
- Minimum charge in dollars.

# Formula
```
MC_LTL = (ppi/104.2) × [45 + (d^(28/19) / 1625)]
```

where 28/19 ≈ 1.474 (economies of scale exponent) and 1625 is the scaling constant.

# Example
```julia
mincharge_ltl(0.0)    # 0.0 (no shipment)
mincharge_ltl(250.0)  # 250 miles → ≈47.10
mincharge_ltl(500.0)  # 500 miles → ≈50.84
```

# References
- M.G. Kay (2023), Freight Transport (course notes), Section 1.5.3, Eq (1.8),
  NC State University. Empirical derivation methodology: Kay & Warsing (2009),
  Int. J. Logistics Research and Applications, 12(3):165–193
"""
function mincharge_ltl(d::Real; ppi=104.2)
    d > _LTL_MAX_DIST && error("LTL minimum charge not defined for d > $(_LTL_MAX_DIST) miles")
    d >= 0 || error("mincharge_ltl: `d` must be non-negative (got $d).")
    _chk(_p_fpos, ppi, "mincharge_ltl", "ppi", "finite and positive")
    return _mincharge_ltl(d; ppi=ppi)
end

# the body of `mincharge_ltl`, unchecked: `charge_ltl`'s body calls it, after `rate_ltl` is finite, so `d <= 3354`
function _mincharge_ltl(d::Real; ppi=104.2)
    d > _LTL_MAX_DIST && error("LTL minimum charge not defined for d > $(_LTL_MAX_DIST) miles")
    d <= 0 && return 0.0
    return (ppi / 104.2) * (45 + d^(28/19) / 1625)
end

# TRN3, TRN4: Matlog's zero tolerance, `tol0 = 1e-4` in `transcharge.m` and `mincharge.m`, tested as `is0`
# does, `abs(x) < tol0` (strict), in the variable's own unit (ton, mile). A shipment weight within it of zero is
# charged nothing (`transcharge`, on `q`); a distance within it of zero carries no minimum charge (`mincharge`,
# on `d`, TL and LTL), so the charge there is the loaded-mile part alone. The one tolerance of `charge_tl`,
# `charge_ltl` and `minTLC`.
const _TOL0 = 1e-4
_is0(x) = abs(x) < _TOL0

# the examples of `charge_tl` below: the 6-ton shipment is Lecture 3.2, Example 1(c) (300 cartons of 40 lb, 9 ft³,
# Raleigh to Gainesville, 532 mi, at the January 2018 TL index of 131.0)
"""
    charge_tl(q, s, d; r=nothing, Kwt=25.0, Kcu=2750.0, ppi=102.7) -> Float64

Calculate TL transport charge (combining distance cost and minimum charge).

# Arguments
- `q`: Shipment weight (tons).
- `s`: Shipment density (lb/ft³).
- `d`: Distance (miles).
- `r`: TL rate per loaded truck-mile (\\\$/mi). When it is not passed it is derived
  from `ppi` as `2.00 * ppi / 102.7` (the \\\$2.00 of the 102.7 baseline, escalated
  with the index; 2.00 at the default `ppi`). A `r` that is passed is used as it is
  and never escalated again, so a caller that has already escalated it gets that rate.
- `Kwt`: Truck weight capacity (tons). Default: 25.0.
- `Kcu`: Truck effective cube capacity (ft³). Default: 2750.0.
- `ppi`: TL Producer Price Index. Default: 102.7.

# Assumes
- `q`, `s`, `d`, `r`, `Kwt`, `Kcu` and `ppi` are single numbers (`r` may be `nothing`). Refused with an error
  otherwise; broadcasting, `charge_tl.(q, s, d)`, charges several shipments.
- The weight `q` is a finite number, zero or more. Refused with an error otherwise (a weight below `-1e-4`,
  `NaN` or `Inf`).
- A weight within `1e-4` ton of zero is charged nothing. Not checked: a stated meaning (the zero tolerance).
- The density `s` is a finite number above zero. Refused with an error otherwise.
- The distance `d` is a number, zero or more (`Inf` included). Refused with an error otherwise (a distance below
  `-1e-4` or `NaN`).
- A zero distance costs nothing, and within `1e-4` mi there is no minimum charge. Not checked: a stated meaning
  (the zero tolerance).
- An infinite distance (a lane not allowed) costs `Inf`. Reported: the charge is `Inf`.
- `r` is `nothing` (derived from `ppi`) or a finite number, zero or more. Refused with an error otherwise.
- `r` and `d` are not zero and infinite together. Refused with an error: the charge would be `NaN`.
- `Kwt` and `Kcu` are numbers above zero. Refused with an error otherwise.
- An infinite `Kwt` or `Kcu` is no limit in that dimension, the other bounds the payload. Not checked: a stated
  meaning.
- `Kwt` and `Kcu` are not both infinite. Refused with an error: no truck would be needed and the charge would be
  the minimum charge alone.
- `ppi` is a finite number above zero. Refused with an error otherwise.
- `q` is in tons, `s` in lb/ft³, `d` in miles, `Kwt` in tons, `Kcu` in ft³, `r` in \\\$/mi already at the index
  `ppi` (a passed `r` is never escalated) and `ppi` is the TL index. Not checked: a unit is not in the number.

# Returns
- Transport charge in dollars.

# Formula
```
c_TL = max(⌈q/q_max⌉ × r × d, MC_TL)
where q_max = min(Kwt, s × Kcu / 2000)
```

The TL minimum charge applies once to the shipment, not once to each truck: Freight Transport (Kay 2023)
defines the independent charge as `max{c_TL, MC_TL}`. The charge is 0
when `q = 0` (no truck is sent) or `d = 0` (the product is already there), as
Freight Transport has it.

**Zero tolerance.** A weight of less
than `1e-4` ton is charged nothing, and a distance of less than `1e-4` mi carries no
minimum charge, so the charge there is `⌈q/q_max⌉ × r × d` alone: a supplier that an
optimizer has placed `9e-9` mi from the facility costs about `2e-8` dollars a truck, not
the minimum charge. At exactly `1e-4` the minimum applies.

# Example
A 6-ton shipment (300 cartons of 40 lb, 9 ft³) from
Raleigh to Gainesville, 532 mi, at the January 2018 TL index of 131.0:

```jldoctest
round(charge_tl(6.0, 40/9, 532; r = 2.00*131.0/102.7, ppi = 131.0); digits = 2)

# output

1357.2
```

The same charge from the index alone: with no `r` the rate is `2.00 * ppi / 102.7`;
a rate that is passed is used as it is:

```jldoctest
c = charge_tl(6.0, 40/9, 532; ppi = 131.0)
(round(c; digits = 2), c == charge_tl(6.0, 40/9, 532; r = 2.00*131.0/102.7, ppi = 131.0),
 charge_tl(6.0, 40/9, 532; r = 3.0, ppi = 131.0))

# output

(1357.2, true, 1596.0)
```

Cube-limited loads need more trucks (`q_max` = 11 ton at 8 lb/ft³, so
30 ton is 3 trucks):

```jldoctest
(charge_tl(10.0, 8.0, 500.0), charge_tl(30.0, 8.0, 500.0))

# output

(1000.0, 3000.0)
```

Two trucks over 10 mi cost one minimum charge (45), not two, as in
`max{c_TL, MC_TL}` (Freight Transport, the independent charge):

```jldoctest
charge_tl(30.0, 30.0, 10.0)

# output

45.0
```

The zero tolerance of `1e-4`: a facility `9e-9` mi
from its supplier pays no minimum charge, a shipment of `9e-5` ton is charged nothing, and
`2e-4` mi is a distance that pays the minimum:

```jldoctest
(charge_tl(10.0, 8.0, 9e-9) < 1e-6, charge_tl(9e-5, 8.0, 500.0), charge_tl(10.0, 8.0, 2e-4))

# output

(true, 0.0, 45.0)
```

# References
- M.G. Kay (2023), Freight Transport (course notes), Section 1.5.1, Eq (1.1-1.2),
  NC State University

# Extended help

The zero charge at `q = 0` or `d = 0`, the independent charge `max{c_TL, MC_TL}` and the zero tolerance `tol0 = 1e-4`
on a weight are those of Matlog's `transcharge`; the zero tolerance on a distance, with no minimum charge within it, is
that of Matlog's `mincharge`.
"""
function charge_tl(q, s, d; r=nothing, Kwt=25.0, Kcu=2750.0, ppi=102.7)
    (q isa Real && s isa Real && d isa Real) ||
        error("charge_tl: `q`, `s` and `d` must be numbers; for several shipments broadcast, `charge_tl.(q, s, d)`.")
    _chk(_p_fnn0, q, "charge_tl", "q", "finite and non-negative")
    _chk(_p_fpos, s, "charge_tl", "s", "finite and positive")
    _chk(_p_nn0, d, "charge_tl", "d", "non-negative")
    (r === nothing || _p_fnn(r)) ||
        error("charge_tl: `r` must be `nothing` or a finite, non-negative number (got $r).")
    (_p_pos(Kwt) && _p_pos(Kcu)) || error("charge_tl: `Kwt` and `Kcu` must be positive (got $Kwt and $Kcu).")
    (isinf(Kwt) && isinf(Kcu)) && error("charge_tl: `Kwt` and `Kcu` cannot both be infinite.")
    _chk(_p_fpos, ppi, "charge_tl", "ppi", "finite and positive")
    (iszero(_tlrate(r, ppi)) && isinf(d)) &&
        error("charge_tl: `r` and `d` cannot be zero and infinite together (the charge would be NaN).")
    return _charge_tl(q, s, d; r=r, Kwt=Kwt, Kcu=Kcu, ppi=ppi)
end

# the body of the shipment form of `charge_tl`, unchecked: `minTLC`'s body calls it
function _charge_tl(q, s, d; r=nothing, Kwt=25.0, Kcu=2750.0, ppi=102.7)
    # nothing to ship (within 1e-4 ton, TRN3), or nowhere to ship it (N4, CR 15)
    (_is0(q) || d == 0) && return 0.0
    rate = _tlrate(r, ppi)                            # derived from ppi only when r is not passed (D5)
    q_max = min(Kwt, s * Kcu / 2000)
    num_trucks = ceil(Int, q / q_max)
    mc = _is0(d) ? 0.0 : _mincharge_tl(ppi)           # no minimum within 1e-4 mi (TRN3, Matlog's mincharge)
    return max(num_trucks * (rate * d), mc)           # one minimum per shipment (N3)
end

"""
    charge_tl(q, sh::Union{NamedTuple,DataFrameRow}, tr) -> Float64

Struct-form overload of [`charge_tl`](@ref). Reads `sh.s, sh.d` and
`tr.r, tr.Kwt, tr.Kcu, tr.ppi`, and calls
`charge_tl(q, sh.s, sh.d; r=tr.r, Kwt=tr.Kwt, Kcu=tr.Kcu, ppi=tr.ppi)`, whose conditions apply to the values.
`sh` may be a `NamedTuple` or `DataFrameRow`. A `sh` without the field `s` or `d`, or a `tr` without one of the
fields `r`, `Kwt`, `Kcu` and `ppi` (`r` included, though `charge_tl(d, tr)` derives it), is refused with an error.
"""
function charge_tl(q, sh::Union{NamedTuple, DataFrames.DataFrameRow}, tr)
    _nofield(sh, :s, :d) === nothing || error("charge_tl: `sh` must have the fields `s` and `d`.")
    f = _nofield(tr, :r, :Kwt, :Kcu, :ppi)
    f === nothing || error("charge_tl: `tr` must have the fields `r`, `Kwt`, `Kcu` and `ppi` (missing `$f`).")
    return charge_tl(q, sh.s, sh.d; r=tr.r, Kwt=tr.Kwt, Kcu=tr.Kcu, ppi=tr.ppi)
end

# the TL rate per loaded mile: `r` as given, or, when it is not, the $2.00 of the 102.7 baseline escalated with the
# index (D5); one expression for both `charge_tl` methods that derive it
_tlrate(r, ppi) = r === nothing ? 2.00 * ppi / 102.7 : r

# the examples of the truckload form below: the first is Lecture 5.2, Example 9 (a route's charge at the base
# index); the second is Lecture 3.3's truck from Raleigh to Gainesville, the charge of a full truckload that
# Lecture 4.3 calls `cTL` (the shipment form at q = qmax)
"""
    charge_tl(d::Real, tr) -> Float64

The charge for one truckload over `d` miles, `max(r·d, MC_TL)`: the loaded miles at the truck's rate, or the TL
minimum charge if that is more. It is the charge of a single truck, whatever it carries, which is
the charge of a route over its miles (`max(2.00 d, MC_TL)` over the route's miles) and what `minTLC`'s TL branch
charges a shipment of at most one truckload. Reads `tr.r` and `tr.ppi`; when `tr` has no `r` (or `r = nothing`),
the rate is derived from `tr.ppi` as `2.00 * ppi / 102.7`, as in the shipment form above. The minimum is
[`mincharge_tl`](@ref)`(tr)`, so `tr.ppi` is required.

The shipment form `charge_tl(q, s, d; ...)` on the same truck is the same charge whenever its `q`, at least
`1e-4` ton, fills at most one truck and `d` is at least `1e-4` mi. This form has no zero rule, so at `d = 0` it is
the minimum charge, as `max(r·d, MC_TL)` is, where the shipment form charges nothing.

# Assumes
- `d` is a number, zero or more (`Inf` included). Refused with an error otherwise (a negative distance or `NaN`).
- A zero distance pays the minimum charge. Not checked: a stated meaning.
- An infinite distance costs `Inf`. Reported: the charge is `Inf`.
- `tr` has the field `ppi`; `r` may be absent. Refused with an error otherwise.
- `tr.r`, when present and not `nothing`, is a finite number, zero or more, and `tr.ppi` is a finite number above
  zero. Refused with an error otherwise.
- `tr.r` and `d` are not zero and infinite together. Refused with an error: the charge would be `NaN`.
- `d` is in miles, `tr.r` in \\\$/mi already at the index `tr.ppi`, and `tr.ppi` is the TL index. Not checked: a
  unit is not in the number.

# Example
At the base index, \\\$2.00 per loaded mile with the minimum charge of \\\$45, a truck sent
100 mi and one sent 10 mi; the same truck with its rate derived from the index:

```jldoctest
tr = (r = 2.00, ppi = 102.7)
(charge_tl(100.0, tr), charge_tl(10.0, tr), charge_tl(100.0, (ppi = 102.7,)))

# output

(200.0, 45.0, 200.0)
```

A truck from Raleigh to Gainesville, 532 mi at the January 2018 TL index of 131.0, is the charge of
a full truckload (the shipment form at `q = qmax`):

```jldoctest
tr = (r = 2.00*131.0/102.7, Kwt = 25, Kcu = 2750, ppi = 131.0)
c = charge_tl(532, tr)
(round(c; digits = 2), c == charge_tl(maxpayld(40/9; Kwt = 25, Kcu = 2750), 40/9, 532; r = tr.r, ppi = 131.0))

# output

(1357.2, true)
```
"""
function charge_tl(d::Real, tr)
    d >= 0 || error("charge_tl: `d` must be non-negative (got $d).")
    hasproperty(tr, :ppi) || error("charge_tl: `tr` must have the field `ppi`.")
    r = hasproperty(tr, :r) ? tr.r : nothing
    (r === nothing || _p_fnn(r)) ||
        error("charge_tl: `tr.r` must be `nothing` or a finite, non-negative number (got $r).")
    _p_fpos(tr.ppi) || error("charge_tl: `tr.ppi` must be finite and positive (got $(tr.ppi)).")
    (iszero(_tlrate(r, tr.ppi)) && isinf(d)) &&
        error("charge_tl: `tr.r` and `d` cannot be zero and infinite together (the charge would be NaN).")
    return max(_tlrate(r, tr.ppi) * d, _mincharge_tl(tr.ppi))
end

# the examples of `charge_ltl` below: the shipment is Lecture 3.2, Example 1(d) (15 cartons of 40 lb, 9 ft³,
# Raleigh to Gainesville, 532 mi, at the January 2018 LTL index of 177.4)
"""
    charge_ltl(q, s, d; ppi=104.2) -> Float64

Calculate LTL transport charge (rate × weight × distance, or minimum charge).

# Arguments
- `q`: Shipment weight (tons).
- `s`: Shipment density (lb/ft³).
- `d`: Distance (miles).
- `ppi`: LTL Producer Price Index. Default: 104.2.

# Assumes
- `q`, `s`, `d` and `ppi` are single numbers. Refused with an error otherwise; broadcasting,
  `charge_ltl.(q, s, d)`, charges several shipments.
- The weight `q` is a finite number, zero or more. Refused with an error otherwise (a weight below `-1e-4`,
  `NaN` or `Inf`).
- A weight within `1e-4` ton of zero is charged nothing. Not checked: a stated meaning (the zero tolerance).
- A weight over 5 ton, or a shipment over 650 ft³, is outside the estimate. Reported: the charge is `Inf`.
- The density `s` is a finite number above zero. Refused with an error otherwise.
- The distance `d` is a number, zero or more (`Inf` included). Refused with an error otherwise (a distance below
  `-1e-4` or `NaN`).
- A zero distance costs nothing, and within `1e-4` mi there is no minimum charge. Not checked: a stated meaning
  (the zero tolerance).
- A weight under 0.075 ton or a distance under 37 mi is priced at the floor of the rate estimate. Not checked: a
  stated meaning.
- A distance over 3,354 mi, `Inf` included, is outside the estimate. Reported: the charge is `Inf`.
- `ppi` is a finite number above zero. Refused with an error otherwise.
- `q` is in tons, `s` in lb/ft³, `d` in miles and `ppi` is the LTL index (not the TL index). Not checked: a unit
  is not in the number.

# Returns
- Transport charge in dollars.

# Formula
```
c_LTL = max(r_LTL × q × d, MC_LTL)
```

The charge is 0 when `q = 0` or `d = 0` (Freight Transport's `MC_LTL = 0` for `q = 0`). The zero tolerance applies as in
[`charge_tl`](@ref): a weight of less than `1e-4` ton is charged
nothing, and a distance of less than `1e-4` mi carries no minimum charge, so the charge there is
`r_LTL × q × d` alone.

# Example
15 cartons of 40 lb, 9 ft³ from Raleigh to Gainesville, 532 mi,
at the January 2018 LTL index of 177.4:

```jldoctest
round(charge_ltl(15 * 40/2000, 40/9, 532; ppi = 177.4); digits = 2)

# output

602.81
```

Nothing shipped costs nothing:

```jldoctest
charge_ltl(0.0, 10.0, 500.0)

# output

0.0
```

# References
- M.G. Kay (2023), Freight Transport (course notes), Section 1.5.2 and 1.5.3,
  Eq (1.5) and (1.8), NC State University

# Extended help

Matlog's `transcharge` charges nothing for a shipment of no weight, as `charge_ltl` does, and has the same zero
tolerance. Version 0.2.8 charged the minimum for a zero-weight shipment.
"""
function charge_ltl(q, s, d; ppi=104.2)
    (q isa Real && s isa Real && d isa Real) ||
        error("charge_ltl: `q`, `s` and `d` must be numbers; for several shipments broadcast, `charge_ltl.(q, s, d)`.")
    _chk(_p_fnn0, q, "charge_ltl", "q", "finite and non-negative")
    _chk(_p_fpos, s, "charge_ltl", "s", "finite and positive")
    _chk(_p_nn0, d, "charge_ltl", "d", "non-negative")
    _chk(_p_fpos, ppi, "charge_ltl", "ppi", "finite and positive")
    return _charge_ltl(q, s, d; ppi=ppi)
end

# the body of `charge_ltl`, unchecked: `minTLC`'s body calls it, inside Optim's objective
function _charge_ltl(q, s, d; ppi=104.2)
    # nothing to ship (within 1e-4 ton, TRN4), or nowhere to ship it (N4, CR 15)
    (_is0(q) || d == 0) && return 0.0
    r = _rate_ltl(q, s, d; ppi=ppi)
    isinf(r) && return Inf
    return max(r * q * d, _is0(d) ? 0.0 : _mincharge_ltl(d; ppi=ppi))   # no minimum within 1e-4 mi (TRN4)
end

"""
    charge_ltl(q, sh::Union{NamedTuple,DataFrameRow}; ppi=104.2) -> Float64

Struct-form overload of [`charge_ltl`](@ref). Reads `sh.s, sh.d` and calls
`charge_ltl(q, sh.s, sh.d; ppi=ppi)`, whose conditions apply to the values. `sh` may be a `NamedTuple` or
`DataFrameRow`; `ppi` is the LTL Producer Price Index keyword (default 104.2). A `sh` without the field `s` or `d`
is refused with an error.
"""
function charge_ltl(q, sh::Union{NamedTuple, DataFrames.DataFrameRow}; ppi=104.2)
    _nofield(sh, :s, :d) === nothing || error("charge_ltl: `sh` must have the fields `s` and `d`.")
    return charge_ltl(q, sh.s, sh.d; ppi=ppi)
end

"""
    maxpayld(s; Kwt=25.0, Kcu=2750.0) -> Float64 or Vector{Float64}

Determine maximum payload limited by weight or cube capacity.

# Arguments
- `s`: Shipment density (lb/ft³).
- `Kwt`: Truck weight capacity (tons). Default: 25.0 (matches `charge_tl`).
- `Kcu`: Truck cube capacity (ft³). Default: 2750.0 (matches `charge_tl`).

# Assumes
- Each density `s` is a finite number, zero or more. Refused with an error otherwise (a negative density, `NaN`
  or `Inf`).
- A zero density has a payload of 0. Not checked: a stated meaning.
- `Kwt` and `Kcu` are numbers above zero. Refused with an error otherwise.
- An infinite `Kwt` or `Kcu` is no limit in that dimension, and both infinite give an infinite payload. Not
  checked: a stated meaning.
- `s`, `Kwt` and `Kcu` broadcast together. Refused with an error otherwise.
- `s` is in lb/ft³, `Kwt` in tons and `Kcu` in ft³. Not checked: a unit is not in the number.

# Returns
- Maximum payload in tons: min(Kwt, s·Kcu/2000).

# Example
```julia
maxpayld(8.0)   # 8 lb/ft³ → 11.0 tons (cube-limited)
maxpayld(15.0)  # 15 lb/ft³ → 20.6 tons (cube-limited)
maxpayld(25.0)  # 25 lb/ft³ → 25.0 tons (weight-limited)
```

# References
- M.G. Kay (2023), Freight Transport (course notes), Section 1.5.1, Eq (1.2),
  NC State University
"""
function maxpayld(s; Kwt=25.0, Kcu=2750.0)
    _chk(_p_fnn, s, "maxpayld", "s", "finite and non-negative")
    _chk_caps("maxpayld", Kwt, Kcu)
    _chk_bcast("maxpayld", "`s`, `Kwt` and `Kcu`", s, Kwt, Kcu)
    return _maxpayld(s; Kwt=Kwt, Kcu=Kcu)
end

# the body of `maxpayld`, unchecked: the truck forms call it at each density, and `minTLC`'s body at its own
_maxpayld(s; Kwt=25.0, Kcu=2750.0) = min.(Kwt, s .* Kcu ./ 2000)

"""
    maxpayld(sh::Union{NamedTuple,DataFrameRow}, tr) -> Float64 or Vector{Float64}

Struct-form overload of [`maxpayld`](@ref). Reads `sh.s, tr.Kwt, tr.Kcu` and
calls `maxpayld(sh.s; Kwt=tr.Kwt, Kcu=tr.Kcu)`, whose conditions apply to the values. `sh` may be a `NamedTuple`
or `DataFrameRow`. A `sh` without the field `s`, or a `tr` without `Kwt` or `Kcu`, is refused with an error.
"""
function maxpayld(sh::Union{NamedTuple, DataFrames.DataFrameRow}, tr)
    (_nofield(sh, :s) === nothing && _nofield(tr, :Kwt, :Kcu) === nothing) ||
        error("maxpayld: `sh` must have the field `s`, and `tr` the fields `Kwt` and `Kcu`.")
    return maxpayld(sh.s; Kwt=tr.Kwt, Kcu=tr.Kcu)
end

# the example of the truck forms below: the first is Lecture 3.4, Example 1 (Code block 2), two suppliers' products
# and their aggregate shipped to three customers; the last is Lecture 3.4's Code block 29, there written
# `maxpayld(s3; Kwt = tr3.Kwt, Kcu = tr3.Kcu)`
"""
    maxpayld(s::Real, tr) -> Float64
    maxpayld(s::AbstractVector, tr) -> Vector
    maxpayld(sh::AbstractDataFrame, tr) -> Vector

The maximum payload on the truck `tr` of one density `s` (lb/ft³), `maxpayld(s; Kwt = tr.Kwt, Kcu = tr.Kcu)`, so
the scalar, vector and table forms all take the truck. And of each shipment, from a vector of densities `s`
or from the table `sh`, whose column `s` it reads: element `i` is `maxpayld(s[i]; Kwt = tr.Kwt, Kcu = tr.Kcu)`, so the
table form equals `[maxpayld(row, tr) for row in eachrow(sh)]`, the row form applied to each row. Reads `tr.Kwt`
and `tr.Kcu`, both required, as the row form does. Each element is the scalar rule computed on its own density,
so a range of densities gives the scalar rule's value at each one (the keyword form `maxpayld(s; Kwt, Kcu)` on a
range does the range's own arithmetic, which can differ in the last place).

# Assumes
- `tr` has the fields `Kwt` and `Kcu` (`r` and `ppi` are not read), and a table `sh` has the column `s`. Refused
  with an error otherwise.
- Each density is a finite number, zero or more, and `Kwt` and `Kcu` are numbers above zero. Refused with an
  error otherwise, once for the vector or the table rather than once for each element.
- A zero density has a payload of 0, and an infinite `Kwt` or `Kcu` is no limit in that dimension. Not checked: a
  stated meaning.
- `s` is in lb/ft³, `Kwt` in tons and `Kcu` in ft³. Not checked: a unit is not in the number.

# Example
Two suppliers' products and the aggregate shipped to the three customers, on a truck of 25 ton and 2,750 ft³:

```jldoctest
using DataFrames
tr = (r = 2, Kwt = 25, Kcu = 2750)
shS = DataFrame(f = [100, 380], s = [30, 120] ./ [10, 4])
sh = vcat(shS, DataFrame(f = sum(shS.f)*[20, 30, 50]/100, s = sum(shS.f)./sum(shS.f./shS.s)))
sh.qmax = maxpayld(sh, tr)
(round.(sh.qmax; digits = 4), sh.qmax == [maxpayld(row, tr) for row in eachrow(sh)])

# output

([4.125, 25.0, 14.3478, 14.3478, 14.3478], true)
```

On densities alone, the cube limits a truck below 18.18 lb/ft³ and the weight above it:

```jldoctest
maxpayld([8.0, 15.0, 25.0], (Kwt = 25, Kcu = 2750))

# output

3-element Vector{Float64}:
 11.0
 20.625
 25.0
```

One density on the truck: a class-100 product of 10 lb/ft³:

```jldoctest
maxpayld(10, (Kwt = 25, Kcu = 2750))

# output

13.75
```
"""
function maxpayld(s::Real, tr)
    _nofield(tr, :Kwt, :Kcu) === nothing || error("maxpayld: `tr` must have the fields `Kwt` and `Kcu`.")
    return maxpayld(s; Kwt = tr.Kwt, Kcu = tr.Kcu)
end
function maxpayld(s::AbstractVector, tr)
    _nofield(tr, :Kwt, :Kcu) === nothing || error("maxpayld: `tr` must have the fields `Kwt` and `Kcu`.")
    Kwt, Kcu = tr.Kwt, tr.Kcu
    _chk(_p_fnn, s, "maxpayld", "s", "finite and non-negative")
    _chk_caps("maxpayld", Kwt, Kcu)
    return [_maxpayld(x; Kwt = Kwt, Kcu = Kcu) for x in s]   # the scalar rule at each density: a range broadcast as a range differs in the last place
end
function maxpayld(sh::AbstractDataFrame, tr)
    hasproperty(sh, :s) || error("maxpayld: `sh` must have the column `s`.")
    return maxpayld(sh.s, tr)
end

# =============================================================================
# Total Logistics Cost
# =============================================================================

# the examples of `totlogcost` below: the first is Lecture 3.3, Example 2 (Code block 16); the second is the case
# of ISE 453 S20 ICA 7-8, recorded in change request CR 14
"""
    totlogcost(q, c, f, a, v, h) -> Float64
    totlogcost(q, c, params) -> Float64

Calculate total logistics cost (transport + inventory).

TLC = TC + IC, where:
- TC (transport cost) = c·f/q  (cost per shipment × annual shipments)
- IC (inventory cost) = q·a·v·h  (avg inventory × value × holding rate)

# Arguments
- `q`: Shipment size (tons).
- `c`: Transport charge per shipment (\\\$).
- `f`: Annual demand (tons/year).
- `a`: Inventory fraction (0-D correction, typically 0.5).
- `v`: Product value (\\\$/ton).
- `h`: Annual holding cost rate (fraction, e.g., 0.25 = 25%/year).
- `params`: Any object with fields `.f`, `.a`, `.v`, `.h` (e.g., NamedTuple
  from [`aggshmt`](@ref) or a DataFrameRow). When it also has a field `avh`
  (as an [`aggshmt`](@ref) result does), the inventory term is `q·avh`, the
  aggregate's own demand-weighted `a·v·h`, instead of `q·a·v·h` from the
  separately averaged `a`, `v` and `h`; the two differ when `h`, `a` and `v`
  are not alike across the aggregated shipments.

# Assumes
- Each shipment size `q` is a finite number. Refused with an error otherwise (`NaN` or `Inf`).
- A shipment of no size (`q` zero or less) with a charge and a demand costs `Inf`; with no charge or no demand
  (`c = 0` or `f = 0`) the transport term is 0. Reported: the cost is `Inf` in the first case, as the edge cases
  below state.
- Each charge `c` is a number, zero or more. Refused with an error otherwise (a negative charge or `NaN`).
- An infinite charge (no feasible charge, as `charge_ltl` returns beyond its range) costs `Inf`. Reported: the
  cost is `Inf`.
- `c` and `f` are not infinite and zero together. Refused with an error: the cost would be `NaN`.
- Each demand `f` is a finite number, zero or more. Refused with an error otherwise.
- `a`, `v` and `h` are finite numbers, zero or more. Refused with an error otherwise.
- `q`, `c`, `f`, `a`, `v` and `h` broadcast together. Refused with an error otherwise.
- `params` has the field `f`, and `avh` or else `a`, `v` and `h`. Refused with an error otherwise. When `avh` is
  present and not `missing` it is a finite number, zero or more, and refused otherwise.
- A `missing` `avh` (a column filled by `vcat(...; cols = :union)`) falls back to `a·v·h`. Not checked: a stated
  meaning.
- `q` is in tons, `c` in \\\$ per shipment of size `q`, `f` in ton/yr, `v` in \\\$/ton and `h` in 1/yr. Not checked:
  a unit is not in the number.

# Returns
- Total logistics cost (\\\$/year).

# Edge cases
- `q = 0` (or less) with a positive charge `c` and demand `f` returns `Inf`: a shipment of
  no size cannot carry the demand. With
  `c = 0` (a shipment that costs nothing, as at `d = 0`) or `f = 0` the transport term is 0.

# Example
200 ton/yr of a \\\$5,000/ton material,
shipped 750 mi in full 15-ton truckloads at \\\$2.00 per loaded mile, carried at
`h = 0.11 + 0.3/1.5`, with constant production and use (`a = 1`):

```jldoctest
qmax = maxpayld(10; Kwt = 24, Kcu = 3000)
c = charge_tl(qmax, 10, 750; r = 2, Kwt = 24, Kcu = 3000)
round(totlogcost(qmax, c, 200, 1, 5000, 0.11 + 0.3/1.5); digits = 2)

# output

43250.0
```

An aggregate of products with different carrying rates, valued by its own `avh`
(150 ton/yr at
\\\$90,000 and `h` = 0.30, 30 ton/yr at \\\$25,000 and `h` = 0.23, `a` = 1; a 2-ton
shipment with no transport charge costs 2 × 23,458.33):

```jldoctest
using DataFrames
agg = aggshmt(DataFrame(f = [150, 30], a = 1, v = [90_000, 25_000], h = [0.30, 0.23]))
round(totlogcost(2.0, 0.0, agg); digits = 2)

# output

46916.67
```

# Extended help

For a shipment of no size with a positive charge and demand, v0.2.8 returned 4.5e19 (`c·f` over `eps()`); the
result is `Inf`.
"""
function totlogcost(q, c, f, a, v, h)
    _chk(_p_fin, q, "totlogcost", "q", "a finite number")
    _chk(_p_cnn, c, "totlogcost", "c", "non-negative")
    _chk(_p_fnn, f, "totlogcost", "f", "finite and non-negative")
    _chk(_p_fnn, a, "totlogcost", "a", "finite and non-negative")
    _chk(_p_fnn, v, "totlogcost", "v", "finite and non-negative")
    _chk(_p_fnn, h, "totlogcost", "h", "finite and non-negative")
    _chk_bcast("totlogcost", "`q`, `c`, `f`, `a`, `v` and `h`", q, c, f, a, v, h)
    _chk_infzero(c, f)
    return _totlogcost(q, c, f, a, v, h)
end

# `c` infinite where `f` is zero: `c·f` is NaN, and no kept meaning of either gives it a value
_infzero(c, f) = isinf(c) && iszero(f)
_chk_infzero(c, f) = any(_infzero.(c, f)) &&
    error("totlogcost: `c` and `f` cannot be infinite and zero together (the cost would be NaN).")

# the body of the six-argument `totlogcost`, unchecked: `minTLC`'s body calls it, inside Optim's objective
function _totlogcost(q, c, f, a, v, h)
    IC = max.(q, 0) .* a .* v .* h
    return _transportcost(q, c, f) .+ IC
end

# CR 14: an aggregate carries its own inventory coefficient `avh`; a missing `avh` (a column
# filled by `vcat(...; cols = :union)`) falls back to a·v·h. B10: the row's own `avh` is `_avh`'s; without one the
# six-argument form multiplies q·a·v·h left to right, as it always has, rather than q·(a·v·h), which `_avh`'s
# product would give and which can differ in the last place
function totlogcost(q, c, p)
    (_nofield(p, :f) === nothing && (_hasavh(p) || _nofield(p, :a, :v, :h) === nothing)) ||
        error("totlogcost: `params` must have the field `f`, and `avh` or `a`, `v` and `h`.")
    if _hasavh(p)
        _chk(_p_fin, q, "totlogcost", "q", "a finite number")
        _chk(_p_cnn, c, "totlogcost", "c", "non-negative")
        _chk(_p_fnn, p.f, "totlogcost", "f", "finite and non-negative")
        _chk(_p_fnn, p.avh, "totlogcost", "params.avh", "finite and non-negative")
        _chk_bcast("totlogcost", "`q`, `c`, `f` and `avh`", q, c, p.f, p.avh)
        _chk_infzero(c, p.f)
        return _totlogcost(q, c, p)
    end
    return totlogcost(q, c, p.f, p.a, p.v, p.h)
end

# the body of the row form, unchecked: `minTLC`'s body calls it
function _totlogcost(q, c, p)
    _hasavh(p) && return _transportcost(q, c, p.f) .+ max.(q, 0) .* _avh(p)
    return _totlogcost(q, c, p.f, p.a, p.v, p.h)
end

# the annual transport cost c·f/q: 0 when c is 0 or f is 0 (nothing is paid), Inf for a positive charge
# with a shipment size of 0 or less (N31; v0.2.8 divided by max(q, eps()) and returned 4.5e18). Works
# for scalars and arrays.
_transportcost(q, c, f) =
    ifelse.((abs.(c) .< eps()) .| iszero.(c .* f), 0.0, ifelse.(q .<= 0, Inf, c .* f ./ q))

# the inventory coefficient of a shipment row: a·v·h, or the aggregate's own `avh` when the row has one that is not
# missing (CR 14)
_hasavh(p) = hasproperty(p, :avh) && !ismissing(getproperty(p, :avh))
_avh(p) = _hasavh(p) ? getproperty(p, :avh) : p.a * p.v * p.h

# the examples of `aggshmt` below: the first is Lecture 3.3, Example 1(m) (Code block 14), the two products of
# Examples 1(a) and 1(l) shipped together; the second is the case of ISE 453 S20 ICA 7-8, recorded in change
# request CR 14; the third is the Matlog `aggshmt` example behind the `N2_agg_q` oracle of
# `test/oracles/transport_edge.csv`
"""
    aggshmt(df::DataFrame) -> NamedTuple

Aggregate multiple shipments into a single equivalent shipment.

The aggregate copies the **first** shipment
(`df[1, :]`), then recomputes the aggregable fields — `f` (sum of demand), `s`
(total-weight / total-volume harmonic-style mean), and `v`/`h`/`a`
(demand-weighted arithmetic means). **Every other field — including the
distance `d` and any routing fields — is passed through unchanged from the first
shipment**, because aggregated shipments share one lane (no distance average).
The output is therefore a *complete* `sh` row that chains directly into
`maxpayld`/`minTLC` with no intervening `combine`.

The result also carries `avh`, the aggregate's inventory coefficient
`Σ fᵢ aᵢ vᵢ hᵢ / Σ fᵢ` (the demand-weighted mean of each product's own `a·v·h`), always
present when the table has `a`, `v` and `h`. [`totlogcost`](@ref) and
[`minTLC`](@ref) use it in place of the product of the separately averaged `a`, `v` and
`h`, which is wrong when those differ across the products. When `h` and `a` are alike
across the shipments, or `v` is, the two agree. `avh` is computed from the rows
aggregated: a hand-edited `a`, `v` or `h` in the result (`merge(agg, (v = ...))`) does not
update it, so pass a new `avh` as well, or drop the field with `Base.structdiff(agg, (avh = 0,))`.
Selecting columns by name with `names(other_table)` or combining with a table that has no
`avh` column drops or rejects it: see NEWS.

# Arguments
- `df`: DataFrame with columns `:f` (demand), `:s` (density), `:v` (value),
        `:h` (holding rate), `:a` (inventory fraction), and typically `:d`
        (distance). If `:f` is missing, `:q` is the weight base: the total is
        written back to `q`, and no `f` is added.

# Assumes
- `df` has at least one row. Refused with an error otherwise.
- `df` has a column `f` or else `q`, the weight base. Refused with an error otherwise.
- Each weight is a finite number, zero or more (not `missing`). Refused with an error otherwise.
- The weights are not all zero. Refused with an error: the means would be `NaN`.
- Each density `s`, when the column is present, is a finite number above zero. Refused with an error otherwise.
- Each `a`, `v` and `h`, when present, is a finite number, zero or more. Refused with an error otherwise.
- The shipments share one lane: every field other than the weight base, `s`, `v`, `h`, `a` and `avh`, the
  distance `d` included, is the first row's. Not checked: a stated meaning (the pass-through above).
- The columns are in the units of `?Logjam.shtr`. Not checked: a unit is not in the number.

# Returns
- NamedTuple: first-row fields with the weight base (`f`, or `q`), `s, v, h, a`
  recomputed, `avh` added, and `d` (plus any other fields) carried through from
  `df[1, :]`.

# Example
Two products shipped
together from Raleigh to Gainesville:

```jldoctest
using DataFrames
sh = DataFrame(f = [20, 80], s = [40/9, 32.16], a = 1, v = [25000, 5000], h = 0.3, d = 532)
agg = aggshmt(sh)
(agg.f, round(agg.s; digits = 2), round(agg.v; digits = 2), agg.d)

# output

(100, 14.31, 9000.0, 532)
```

The inventory coefficient of products with different carrying rates is the
demand-weighted mean of their own `a·v·h`, not the product of the separate means
(150 ton/yr at \\\$90,000 and
`h` = 0.30, 30 ton/yr at \\\$25,000 and `h` = 0.23, `a` = 1):

```jldoctest
using DataFrames
agg = aggshmt(DataFrame(f = [150, 30], a = 1, v = [90_000, 25_000], h = [0.30, 0.23]))
(round(agg.avh; digits = 2), round(agg.a * agg.v * agg.h; digits = 2))

# output

(23458.33, 22826.39)
```

With shipment sizes `q` and no demand `f`, the sizes are summed into `q`:

```jldoctest
using DataFrames
df = DataFrame(q = [10.0, 20.0, 15.0], s = [8.0, 10.0, 6.0], v = [1000.0, 1500.0, 800.0],
               h = [0.25, 0.25, 0.25], a = [0.5, 0.5, 0.5])
agg = aggshmt(df)
(agg.q, hasproperty(agg, :f))

# output

(45.0, false)
```

# Extended help

The aggregate follows Matlog's `aggshmt.m`: it copies the first shipment, because aggregated shipments share one
lane, and a table with no `f` has its sizes `q` summed into `q`. Matlog's `aggshmt` averages `a`, `v` and `h`
separately and does not carry `avh`; carrying it is a departure, recorded in NEWS. The last example is the Matlog
`aggshmt` example.
"""
function aggshmt(df::DataFrame)
    nrow(df) >= 1 || error("aggshmt: `df` must have at least one row.")
    (hasproperty(df, :f) || hasproperty(df, :q)) || error("aggshmt: `df` must have a column `f` or `q`.")
    # Weight base: f if available, otherwise q (Matlog Note 1); the total goes back into it (N2)
    wcol = hasproperty(df, :f) ? :f : :q
    weight = df[!, wcol]
    all(_p_fnn, weight) || error("aggshmt: `df.$wcol` must hold finite, non-negative numbers.")
    all(iszero, weight) && error("aggshmt: `df.$wcol` must not be all zero.")
    hasproperty(df, :s) && (all(_p_fpos, df.s) || error("aggshmt: `df.s` must hold finite, positive numbers."))
    for nm in (:v, :h, :a)
        hasproperty(df, nm) && (all(_p_fnn, df[!, nm]) ||
            error("aggshmt: `df.$nm` must hold finite, non-negative numbers."))
    end
    total = sum(weight)

    # Start from the first shipment so d and every other field pass through
    # unchanged (Matlog Note 3: aggregated shipments share one lane).
    upd = Dict{Symbol,Any}(wcol => total)
    hasproperty(df, :s) && (upd[:s] = total / sum(weight ./ df.s))   # total-wt/total-vol
    hasproperty(df, :v) && (upd[:v] = sum(weight ./ total .* df.v))  # demand-weighted mean
    hasproperty(df, :h) && (upd[:h] = sum(weight ./ total .* df.h))
    hasproperty(df, :a) && (upd[:a] = sum(weight ./ total .* df.a))
    # CR 14: the aggregate's own inventory coefficient, the demand-weighted mean of each product's a·v·h
    if hasproperty(df, :a) && hasproperty(df, :v) && hasproperty(df, :h)
        upd[:avh] = sum(weight ./ total .* (df.a .* df.v .* df.h))
    end

    return merge(NamedTuple(df[1, :]), (; upd...))
end

# the examples of `minTLC` below: the first two are Lecture 3.3, Example 1 (Code block 12), 20 ton/yr of a
# $25,000/ton product (and, at $85,000/ton, Example 1(k)); the LTL bounds' units (the density converted to tons)
# follow the lectures' convention
"""
    minTLC(sh; tr = nothing, ppi_ltl = nothing) -> NamedTuple
    minTLC(sh, tr, ppi_ltl) -> NamedTuple

Independent shipment size that minimises total logistics cost (TLC), checking
TL only, LTL only, or both modes depending on which arguments are provided. The
carrier and the LTL index are given by keyword (`tr`, `ppi_ltl`) or positionally, as in
`minTLC(sh, tr, ppi_ltl)`.

**The positional form is kept and unchanged:** its third argument is the *LTL* PPI, while `tr.ppi` is the TL PPI, and
the keyword form says which is which. Giving the same argument both ways is an `ArgumentError`.

# Call modes

- **TL-only** (`minTLC(sh, tr)` or `minTLC(sh; tr)`): Optimises over TL shipment size
  using the closed-form EOQ expression; no LTL index.
- **LTL-only** (`minTLC(sh, nothing, ppi)` or `minTLC(sh; ppi_ltl)`): Optimises over LTL
  shipment size using Optim.jl one-dimensional minimisation; no carrier.
- **Both** (`minTLC(sh, tr, ppi)` or `minTLC(sh; tr, ppi_ltl)`): Computes both optimal
  sizes and returns the mode with the lower TLC; `isLTL = true` iff LTL is selected.
- **Degenerate** (`minTLC(sh)` — neither provided): Returns
  `(qᵒ=nothing, TLCᵒ=Inf, isLTL=false)`.
- **Zero distance** (`sh.d` within `1e-4` mi of 0, the zero tolerance, with `tr` or
  `ppi` given): nothing is shipped, so the result is `(qᵒ=0.0, TLCᵒ=0.0, isLTL=false)` in
  every call mode.

# Arguments

- `sh`: Per-shipment parameters; a `NamedTuple` or `DataFrameRow` with fields
  `f` (demand, ton/yr), `s` (density, lb/ft³), `a` (inventory fraction), `v`
  (unit value, \\\$/ton), `h` (holding rate, 1/yr), `d` (distance, mi). A row with
  an `avh` field (an [`aggshmt`](@ref) result) is sized and costed with `avh` in place
  of `a·v·h`.
- `tr`: Carrier `NamedTuple` with fields `r`, `Kwt`, `Kcu`, `ppi` (TL). Pass
  `nothing` (or leave out) for LTL-only mode.
- `ppi_ltl`: LTL Producer Price Index scalar (the third positional argument).
  Pass `nothing` (or leave out) for TL-only mode.

# Assumes
- The carrier and the LTL index are each given once, positionally or by keyword. Refused with an `ArgumentError`
  otherwise.
- With neither a carrier nor an LTL index there is nothing to size. Reported: the result is
  `(qᵒ=nothing, TLCᵒ=Inf, isLTL=false)`, and no field of `sh` is read.
- `sh` has the fields the mode reads: `d`, `f`, `s`, and `avh` or else `a`, `v` and `h`. Refused with an error
  otherwise.
- The distance `sh.d` is a number, zero or more (`Inf` included). Refused with an error otherwise (a distance
  below `-1e-4` or `NaN`).
- A shipment within `1e-4` mi of its destination is sized 0 at no cost. Not checked: a stated meaning (the
  zero tolerance).
- Beyond 3,354 mi there is no LTL option. Not checked: a stated meaning; LTL is left out.
- An infinite distance (a lane not allowed) has no finite cost. Reported: with a carrier the TL answer has
  `TLCᵒ = Inf` at `qᵒ` the payload, and LTL is left out.
- The demand `sh.f` is a finite number, zero or more. Refused with an error otherwise.
- The density `sh.s` is a finite number above zero. Refused with an error otherwise.
- Below 0.231 lb/ft³ (150/650) there is no LTL size. Not checked: a stated meaning; LTL is left out.
- `sh.a`, `sh.v` and `sh.h`, or `sh.avh` when present and not `missing`, are finite numbers, zero or more
  (`a·v·h = 0` is valid: no inventory cost, so TL ships a full payload). Refused with an error otherwise.
- With a carrier, `sh.f` and `a·v·h` are not both zero. Refused with an error: there is nothing to balance.
- With a carrier, an infinite `sh.d` is not combined with `sh.f = 0` or `tr.r = 0`. Refused with an error: the
  size would be `NaN`.
- `tr` has the fields `r`, `Kwt`, `Kcu` and `ppi`, and `tr.r` is a number (it is not derived from `ppi`). Refused
  with an error otherwise.
- `tr.r` is a finite number, zero or more. Refused with an error otherwise.
- `tr.Kwt` and `tr.Kcu` are above zero and not both infinite (one infinite is no limit in that dimension).
  Refused with an error otherwise.
- `tr.ppi` is a finite number above zero. Refused with an error otherwise.
- `ppi_ltl` is a finite number above zero. Refused with an error otherwise.
- The LTL total cost is unimodal between 0.075 ton and `qmax_ltl(sh.s)`, so that the bracketed search finds its
  minimum. Not checked: no code can test it.
- `ppi_ltl` is the LTL index while `tr.ppi` is the TL index, and the units are those of `?Logjam.shtr`. Not
  checked: a unit is not in the number.

# Returns

`NamedTuple` with fields:
- `qᵒ`: Optimal shipment size (ton); `nothing` in the degenerate case.
- `TLCᵒ`: Minimum total logistics cost (\\\$/yr); `Inf` in the degenerate case.
- `isLTL`: `true` if LTL is selected, `false` if TL is selected (or degenerate).

# LTL search bounds

The Optim search for the LTL optimal `q` uses hard-coded bounds:
- Lower: `150/2000` ton (150 lb, the LTL minimum shipment weight).
- Upper: [`qmax_ltl`](@ref)`(sh.s)` = `min(5, 650·sh.s/2000)` ton — the smaller of the LTL
  weight ceiling (5 ton = 10,000 lb) and the density-derived cube-out limit (650 ft³ ×
  density converted to tons).

**Bracket guard.** For a density below `150/650` ≈ 0.231 lb/ft³ the upper bound
is below the lower one: no LTL shipment is possible, and the LTL option is left out as if
`ppi_ltl` were not given.

# Beyond the LTL estimate's range

`rate_ltl` is `Inf` beyond 3,354 mi, so no LTL size has a finite cost there and **no LTL option
exists: the call does not warn or throw**. LTL-only returns `(qᵒ=nothing, TLCᵒ=Inf, isLTL=false)`
and the both-modes call returns the TL result. Check `sh.d <= 3354` first where it matters.

# Example
20 ton/yr of a \\\$25,000/ton, 40 lb, 9 ft³ product
shipped 532 mi from Raleigh to Gainesville at the January 2018 PPIs (TL 131.0, LTL 177.4);
TL is selected. At \\\$85,000/ton LTL is selected.

```jldoctest
sh = (f=20.0, s=40/9, a=1.0, v=25_000.0, h=0.30, d=532.0)
tr = (r=2.00*131.0/102.7, Kwt=25.0, Kcu=2750.0, ppi=131.0)
result = minTLC(sh, tr, 177.4)
(round(result.qᵒ; digits = 4), round(result.TLCᵒ; digits = 2), result.isLTL)

# output

(1.9024, 28536.25, false)
```

The keyword form is the same call:

```jldoctest
sh = (f=20.0, s=40/9, a=1.0, v=85_000.0, h=0.30, d=532.0)
tr = (r=2.00*131.0/102.7, Kwt=25.0, Kcu=2750.0, ppi=131.0)
result = minTLC(sh; tr = tr, ppi_ltl = 177.4)
(result == minTLC(sh, tr, 177.4), round(result.qᵒ; digits = 4), round(result.TLCᵒ; digits = 2), result.isLTL)

# output

(true, 0.2735, 47801.01, true)
```

Beyond 3,354 mi there is no LTL option (the estimate's range, Kay & Warsing 2009):

```jldoctest
sh = (f=20.0, s=40/9, a=1.0, v=25_000.0, h=0.30, d=4000.0)
minTLC(sh; ppi_ltl = 177.4)

# output

(qᵒ = nothing, TLCᵒ = Inf, isLTL = false)
```

# Extended help

The zero tolerance of `1e-4` mi is Matlog's. Matlog also leaves the LTL option out when no LTL size exists, as
`minTLC` does for a density below 150/650 lb/ft³, where v0.2.8 stopped with an error from the optimizer. Version
0.2.8 sized a zero-distance shipment by the TL minimum charge, and until the zero tolerance so did a distance such
as the `9e-9` mi an optimizer leaves between a facility and its supplier.
"""
function minTLC(sh, tr_pos=nothing, ppi_pos=nothing; tr=nothing, ppi_ltl=nothing)
    tr, ppi = _mintlc_modes(tr_pos, ppi_pos, tr, ppi_ltl)
    _mintlc_chk_args(tr, ppi)
    if tr !== nothing || ppi !== nothing
        _mintlc_chk_fields(sh, false)
        _mintlc_chk_row(sh, tr, ppi, nothing)
    end
    return _minTLC(sh, tr, ppi)
end

# the body of the row form of `minTLC`, unchecked: the table form calls it for each row
function _minTLC(sh, tr, ppi)
    qᵒ, TLCᵒ, isLTL = nothing, Inf, false
    # CR 15, TRN3: a shipment over zero distance (within 1e-4 mi) costs nothing, so it is sized 0 and its TLC is 0
    (tr !== nothing || ppi !== nothing) && _is0(sh.d) && return (qᵒ = 0.0, TLCᵒ = 0.0, isLTL = false)
    if tr !== nothing
        qTL = min(sqrt((sh.f * max(tr.r*sh.d, _mincharge_tl(tr.ppi))) / _avh(sh)),   # a·v·h, or an aggregate's avh (CR 14)
                  _maxpayld(sh.s; Kwt=tr.Kwt, Kcu=tr.Kcu))
        TLCtl = _totlogcost(qTL, _charge_tl(qTL, sh.s, sh.d; r=tr.r, Kwt=tr.Kwt, Kcu=tr.Kcu, ppi=tr.ppi), sh)
        qᵒ, TLCᵒ = qTL, TLCtl
    end
    if ppi !== nothing && _LTL_MIN_WEIGHT < _qmax_ltl(sh.s)      # bracket guard: below 0.231 lb/ft³ there is no LTL size
        qLTL = optimize(q -> _totlogcost(q, _charge_ltl(q, sh.s, sh.d; ppi=ppi), sh),
                        _LTL_MIN_WEIGHT, _qmax_ltl(sh.s)).minimizer
        TLCltl = _totlogcost(qLTL, _charge_ltl(qLTL, sh.s, sh.d; ppi=ppi), sh)
        if TLCltl < TLCᵒ
            qᵒ, TLCᵒ, isLTL = qLTL, TLCltl, true
        end
    end
    return (qᵒ = qᵒ, TLCᵒ = TLCᵒ, isLTL = isLTL)
end

# the carrier and the LTL index of a minTLC call, given positionally or by keyword but not both (S6)
function _mintlc_modes(tr_pos, ppi_pos, tr, ppi_ltl)
    (tr_pos !== nothing && tr !== nothing) &&
        throw(ArgumentError("minTLC: the carrier is given both positionally and as `tr =`"))
    (ppi_pos !== nothing && ppi_ltl !== nothing) &&
        throw(ArgumentError("minTLC: the LTL PPI is given both positionally and as `ppi_ltl =`"))
    return (tr === nothing ? tr_pos : tr), (ppi_ltl === nothing ? ppi_pos : ppi_ltl)
end

# the checks of `minTLC` on the carrier and the LTL index, once for a call or a table
function _mintlc_chk_args(tr, ppi)
    if tr !== nothing
        (_nofield(tr, :r, :Kwt, :Kcu, :ppi) === nothing && tr.r isa Real) ||
            error("minTLC: `tr` must have the fields `r`, `Kwt`, `Kcu` and `ppi`, with `r` a number.")
        _p_fnn(tr.r) || error("minTLC: `tr.r` must be finite and non-negative (got $(tr.r)).")
        (_p_pos(tr.Kwt) && _p_pos(tr.Kcu) && !(isinf(tr.Kwt) && isinf(tr.Kcu))) ||
            error("minTLC: `tr.Kwt` and `tr.Kcu` must be positive and not both infinite.")
        _p_fpos(tr.ppi) || error("minTLC: `tr.ppi` must be finite and positive (got $(tr.ppi)).")
    end
    ppi === nothing || _p_fpos(ppi) || error("minTLC: `ppi_ltl` must be finite and positive (got $ppi).")
    return nothing
end

# the fields (a row) or columns (a table) of `sh` that `minTLC` reads in every mode but the degenerate one
function _mintlc_chk_fields(sh, table::Bool)
    what = table ? "column" : "field"
    for nm in (:f, :s, :d)
        hasproperty(sh, nm) || error("minTLC: `sh` must have the $what `$nm`.")
    end
    return nothing
end

# the checks of `minTLC` on the values of one row of `sh`; `rn` is the row's number in a table, or `nothing`
function _mintlc_chk_row(sh, tr, ppi, rn)
    pre = rn === nothing ? "minTLC: " : "minTLC: row $rn: "
    _p_nn0(sh.d) || error(pre, "`sh.d` must be non-negative (got $(sh.d)).")
    _p_fnn(sh.f) || error(pre, "`sh.f` must be finite and non-negative (got $(sh.f)).")
    _p_fpos(sh.s) || error(pre, "`sh.s` must be finite and positive (got $(sh.s)).")
    if _hasavh(sh)
        _p_fnn(sh.avh) || error(pre, "`sh.avh` must be finite and non-negative (got $(sh.avh)).")
    else
        _nofield(sh, :a, :v, :h) === nothing ||
            error(pre, "`sh` must have the field `avh`, or the fields `a`, `v` and `h`.")
        for nm in (:a, :v, :h)
            x = getproperty(sh, nm)
            _p_fnn(x) || error(pre, "`sh.$nm` must be finite and non-negative (got $x).")
        end
    end
    if tr !== nothing
        (iszero(sh.f) && iszero(_avh(sh))) &&
            error(pre, "`sh.f` and `a·v·h` cannot both be zero when a carrier `tr` is given.")
        (isinf(sh.d) && (iszero(sh.f) || iszero(tr.r))) &&
            error(pre, "an infinite `sh.d` cannot be combined with `sh.f = 0` or `tr.r = 0` when a carrier `tr` is given (the size would be NaN).")
    end
    return nothing
end

# the example of the table form below: the $85,000 product of Lecture 3.3, Example 1(k), and a second product
# (Example 1(l), Code block 13)
"""
    minTLC(sh::AbstractDataFrame, tr, ppi_ltl) -> DataFrame
    minTLC(sh::AbstractDataFrame; tr = nothing, ppi_ltl = nothing) -> DataFrame

The minimum-TLC shipment of every row of the table `sh`: a new table, `sh`'s columns unchanged and in their
order, with the columns `qᵒ`, `TLCᵒ` and `isLTL` added, each row's values those of the row form
`minTLC(row, tr, ppi_ltl)` above. It is what
`transform!(sh, AsTable(:) => ByRow(row -> minTLC(row, tr, ppi_ltl)) => AsTable)` gives, with `sh` itself left as it
was. The call modes are the row form's (TL only, LTL only, both; positional or keyword), and each row reads the
fields the row form reads. A `qᵒ`, `TLCᵒ` or `isLTL` column already in `sh`, from an earlier call, is replaced
in its place, as `transform!` replaces it.

# Assumes
- The table has the columns the mode reads (`d`, `f`, `s`, and `avh` or else `a`, `v` and `h`), and `tr` and
  `ppi_ltl` meet the conditions of the row form. Refused with an error otherwise, once for the table.
- Each row meets the conditions of the row form on its values. Refused with an error that names the row, before
  any row is sized.

# Example
The \\\$85,000/ton product (20 ton/yr, 40 lb, 9 ft³) and a second product, 80 ton/yr of
Class 60 material (32.16 lb/ft³) worth \\\$5,000/ton, both shipped 532 mi at the January 2018 PPIs; the first is
selected LTL, the second TL:

```jldoctest
using DataFrames
tr = (r = 2.00*131.0/102.7, Kwt = 25, Kcu = 2750, ppi = 131.0)
sh = DataFrame(f = [20, 80], s = [40/9, 32.16], a = 1, v = [85_000, 5000], h = 0.3, d = 532)
res = minTLC(sh, tr, 177.4)
(names(res), round.(res.qᵒ; digits = 4), round.(res.TLCᵒ; digits = 2), res.isLTL)

# output

(["f", "s", "a", "v", "h", "d", "qᵒ", "TLCᵒ", "isLTL"], [0.2735, 8.5079], [47801.01, 25523.6], Bool[1, 0])
```
"""
function minTLC(sh::AbstractDataFrame, tr_pos = nothing, ppi_pos = nothing; tr = nothing, ppi_ltl = nothing)
    tr, ppi = _mintlc_modes(tr_pos, ppi_pos, tr, ppi_ltl)
    _mintlc_chk_args(tr, ppi)
    if tr !== nothing || ppi !== nothing
        _mintlc_chk_fields(sh, true)
        for (i, row) in enumerate(eachrow(sh))
            _mintlc_chk_row(row, tr, ppi, i)
        end
    end
    res = [_minTLC(row, tr, ppi) for row in eachrow(sh)]
    out = DataFrame(sh; copycols = true)
    out.qᵒ = [x.qᵒ for x in res]
    out.TLCᵒ = [x.TLCᵒ for x in res]
    out.isLTL = [x.isLTL for x in res]
    return out
end
