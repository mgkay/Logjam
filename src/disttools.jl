# DistTools - Distance calculation functions

"""
    dgc(xy₁, xy₂; unit=:mi) -> Float64

Calculate the great circle distance between two points.

Uses the haversine formula to compute the shortest distance over the Earth's surface
between two points specified by longitude-latitude coordinates, on a sphere of constant
radius, 3958.75 mi or 6371.00 km.

# Arguments
- `xy₁`: Tuple or vector of (longitude, latitude) for the first point.
- `xy₂`: Tuple or vector of (longitude, latitude) for the second point.
- `unit`: Distance unit — `:mi` (miles, default), `:km` (kilometers), or `:rad` (radians of arc).

# Assumes
- Each point is a (longitude, latitude) pair in degrees, a tuple or vector of length 2. Refused with an error
  otherwise. The order is not checked: a swapped pair is itself a valid pair, and is read as given.
- `unit` is `:mi`, `:km` or `:rad`. Refused with an error otherwise.
- Each coordinate is a finite number. Refused with an error otherwise.
- Latitude is between -90 and 90. Refused with an error otherwise.
- A longitude beyond 180 in size is read as the same meridian, since the haversine is periodic in longitude. Not
  checked: a stated meaning.

# Returns
- Great circle distance in the specified unit.

The sphere has a constant radius. A model with a latitude-dependent radius differs from it by less than 0.1% at the
latitudes of North Carolina, below the precision of typical location data.

# Example
Distance from Raleigh to Charlotte (rounded for a stable, cross-platform doctest — the
raw `Float64` carries full precision).

```jldoctest
round(dgc((-78.6382, 35.7796), (-80.8431, 35.2271)); digits=1)

# output

129.8
```

# Extended help
Matlog's `dists` uses a latitude-dependent radius instead of the sphere's. The two differ by less than 0.1% at the
latitudes of North Carolina (Raleigh to Charlotte, 129.759 mi on the sphere and 129.655 mi with Matlog's radius), below
the precision of typical location data, so a Matlog or 2022 MATLAB great-circle number agrees with `dgc` to about three
significant figures. The arc itself (`unit = :rad`) is the same in both.
"""
function dgc(xy1, xy2; unit=:mi)
    length(xy1) == length(xy2) == 2 || error("Inputs must have length 2.")
    unit in (:mi, :km, :rad) || error("Unit must be :mi, :km, or :rad")   # a tuple: no allocation per call (A5)
    _checkpoint(xy1, "dgc")
    _checkpoint(xy2, "dgc")
    return _gcunit(_haversine(xy1, xy2), unit)
end

# The coordinates of one (longitude, latitude) pair are finite and its latitude is within the poles.
function _checkpoint(xy, fn)
    for v in xy
        (v isa Real && isfinite(v)) || error("$fn: coordinates must be finite numbers; got ($(xy[1]), $(xy[2])).")
    end
    -90 <= xy[2] <= 90 || error("$fn: latitude must be between -90 and 90; got $(xy[2]).")
    return nothing
end

# the body as v0.3.2 had it, for the callers inside Logjam that pass points of their own making (a data table's
# coordinates, a point of a network): the check runs once at the public method, not once for each pair
function _dgc(xy1, xy2; unit=:mi)
    length(xy1) == length(xy2) == 2 || error("Inputs must have length 2.")
    unit in (:mi, :km, :rad) || error("Unit must be :mi, :km, or :rad")
    return _gcunit(_haversine(xy1, xy2), unit)
end

# The great-circle arc in radians between two (lon, lat) points, by the haversine formula; `dgc` and the metric
# kernel's great circle share it, so the two are the same arithmetic.
@inline function _haversine(xy1, xy2)
    dx, dy = xy2[1] - xy1[1], xy2[2] - xy1[2]
    a = sind(dy / 2)^2 + cosd(xy1[2]) * cosd(xy2[2]) * sind(dx / 2)^2
    return 2 * asin(min(sqrt(a), 1.0))
end

# An arc in radians in the requested unit, on the sphere of 3958.75 mi or 6371.00 km.
@inline function _gcunit(dist_rad, unit)
    if unit == :rad
        return dist_rad
    elseif unit == :mi
        return dist_rad * 3958.75
    else  # :km
        return dist_rad * 6371.00
    end
end

# N5: a vector against a 1×k row (or any two arrays of different shape) used to broadcast silently:
# d1([0, 0], [3 4]) was 14.0 and d2 gave 7.07. Arrays must have the same shape; anything else
# (tuples, ranges) must have the same length.
function _samepoint(x₁, x₂, f::Symbol)
    ok = (x₁ isa AbstractArray && x₂ isa AbstractArray) ? size(x₁) == size(x₂) : length(x₁) == length(x₂)
    ok || throw(DimensionMismatch(
        "$f: the two points must have the same shape (got $(x₁ isa AbstractArray ? size(x₁) : length(x₁)) " *
        "and $(x₂ isa AbstractArray ? size(x₂) : length(x₂))); a row of a matrix is `P[i, :]`, not `P[i:i, :]`."))
    return nothing
end

"""
    d1(x₁, x₂) -> Float64

Calculate rectilinear (Manhattan, L₁) distance between two points.

# Arguments
- `x₁`: First point (vector or tuple).
- `x₂`: Second point (same dimension as x₁).

# Returns
- Sum of absolute differences: Σ|x₁ᵢ - x₂ᵢ|.

# Assumes
- The two points have the same shape: for example a vector against a 1×k row (`P[i:i, :]`) such as
  `d1([0, 0], [3 4])`, which broadcasting would otherwise turn into a wrong number. Refused with a
  `DimensionMismatch` otherwise.
- Each coordinate is a finite number. Refused with an error otherwise.

# Example
```jldoctest
(d1([0, 0], [3, 4]), d1([1, 2, 3], [4, 6, 2]))

# output

(7.0, 8.0)
```
"""
function d1(x₁, x₂)
    _samepoint(x₁, x₂, :d1)
    _finitepoints(x₁, x₂, "d1")
    return float(sum(abs.(x₁ .- x₂)))
end

# every coordinate of both points is a finite number
function _finitepoints(x₁, x₂, fn)
    for x in (x₁, x₂), v in x
        (v isa Real && isfinite(v)) || error("$fn: coordinates must be finite numbers; got $v.")
    end
    return nothing
end

"""
    d2(x₁, x₂) -> Float64

Calculate Euclidean (L₂) distance between two points.

# Arguments
- `x₁`: First point (vector or tuple).
- `x₂`: Second point (same dimension as x₁).

# Returns
- Euclidean distance: √(Σ(x₁ᵢ - x₂ᵢ)²).

# Assumes
- The two points have the same shape, as for [`d1`](@ref). Refused with a `DimensionMismatch` otherwise.
- Each coordinate is a finite number. Refused with an error otherwise.

# Example
```jldoctest
d2([0, 0], [3, 4])

# output

5.0
```
"""
function d2(x₁, x₂)
    _samepoint(x₁, x₂, :d2)
    _finitepoints(x₁, x₂, "d2")
    return sqrt(sum((x₁ .- x₂).^2))
end

# N19: an integer `p` such as 3 is the same metric as 3.0. S15: the `unit` synonym for a great-circle `p`, and one
# point against a point set returning a vector.
"""
    dists(X1, X2[, p]; unit) -> Matrix{Float64}
    dists(x, X2[, p]; unit) -> Vector{Float64}

Compute distance matrix between two point sets using specified metric.

# Arguments
- `X1`: m×n matrix of m points in n dimensions
- `x`: a single point, a vector of n coordinates, in place of `X1`
- `X2`: k×n matrix of k points in n dimensions
- `p`: Distance metric (default: `2`)
  - `1`: Rectilinear (Manhattan, l₁) distance
  - `2`: Euclidean (l₂) distance (default)
  - real `p ≥ 1` (incl. `Inf`): general lₚ metric `(Σ|Δ|ᵖ)^(1/p)`; `Inf` gives the
    Chebychev (l∞) distance `maximum(abs, Δ)`; an integer `p` such as `3` is the same
    metric as `3.0`
  - `:mi`, `:km`, `:rad`: Great circle distance (requires n=2, lon-lat coordinates);
    `:rad` returns radians of arc
- `unit`: a synonym for `p` when `p` is a great-circle unit, so that `dists(X1, X2; unit = :mi)`
  is `dists(X1, X2, :mi)` and reads like [`dgc`](@ref) and [`dgca`](@ref). Passing both
  `p` and `unit` is an error.

# Assumes
- `p` is a number at least 1 or one of `:mi`, `:km`, `:rad`; `p` and `unit` are not both given, and `unit` is a
  Symbol. Refused with an error otherwise.
- Under `p = 1` or `p = 2` the two point sets have the same number of columns, and under a great-circle unit each
  has two. Refused otherwise: with a `DimensionMismatch` under `p = 1` or `p = 2`, with an error under a great-circle
  unit.
- Under a general `p` (such as `3.0` or `Inf`), point sets with different numbers of columns are broadcast, so that a
  one-column set against a k-column one gives what broadcasting gives; any other pair of shapes raises
  broadcasting's `DimensionMismatch`. Not checked: a stated meaning.
- `p = Inf` is the Chebychev metric. Not checked: a stated meaning.
- Each coordinate is a finite number. Refused with an error otherwise, naming the first row that holds a value that
  is not.
- Under a great-circle unit, each latitude is between -90 and 90. Refused with an error otherwise.
- Under a great-circle unit, the columns are longitude then latitude. Not checked: a pair of columns in the other order
  is a valid pair of columns.

# Returns
- `D`: m×k matrix where D[i,j] = distance from X1[i,:] to X2[j,:]
- for a single point `x`, the length-k vector of its distances to the rows of `X2`, so
  `dists(x, X2, :mi)` replaces `vec(dists(reshape(x, 1, :), X2, :mi))`

Integer `p ∈ {1,2}` dispatches to the specialized l₁/l₂ computation; any other real value
(e.g. `1.5`, `3`, `3.0`, `Inf`) uses the general lₚ one. `p < 1` errors (not a metric).

# Formulation
For ``x, y \\in \\mathbb{R}^n`` and metric parameter ``p``,

```math
d_p(x,y) = \\Big(\\sum_{t=1}^{n} |x_t - y_t|^{p}\\Big)^{1/p}, \\quad p \\in [1,\\infty);
\\qquad d_\\infty(x,y) = \\max_{t} |x_t - y_t| \\;\\text{(Chebychev)} .
```

The symbol forms ``:mi``/``:km`` return the great-circle distance on the sphere in the
named unit, and ``:rad`` returns radians of arc.

# Examples
Euclidean (default):

```jldoctest
X1 = [0.0 0.0; 10.0 0.0]
X2 = [5.0 0.0; 5.0 5.0]
dists(X1, X2)

# output

2×2 Matrix{Float64}:
 5.0  7.07107
 5.0  7.07107
```

Great-circle distance from lon-lat coordinates (rounded for a stable doctest):

```jldoctest
cities = [-78.64 35.78; -122.42 37.77]   # Raleigh, San Francisco
dc = [-77.04 38.91]                       # Washington, DC
round.(dists(cities, dc, :mi); digits=1)  # statute miles

# output

2×1 Matrix{Float64}:
  233.4
 2434.8
```

Other metrics follow the same call form: `dists(X1, X2, 1)` (Manhattan), `dists(X1, X2,
3.0)` (general lₚ), `dists(X1, X2, Inf)` (Chebychev), and `:km`/`:rad` for great-circle in
kilometers or radians.

See also: [`dgc`](@ref), [`d1`](@ref), [`d2`](@ref)

# Extended help
`dists` replaces Matlog's `Dgc` with one interface for every metric.
"""
function dists(X1::AbstractMatrix, X2::AbstractMatrix, p=nothing; unit=nothing)
    k = _metric(p, unit)
    _distcheck("dists", X1, X2, k, "X1", "X2")
    return _dists(X1, X2, k)
end

# S15: one point against a point set returns a vector of distances.
function dists(x::AbstractVector, X2::AbstractMatrix, p=nothing; unit=nothing)
    k = _metric(p, unit)
    X1 = reshape(x, 1, :)
    _distcheck("dists", X1, X2, k, "x", "X2")
    return vec(_dists(X1, X2, k))
end

# The checks of `dists` and of the functions that read its metric, in the order v0.3.2 raised them (the metric, then the
# shape of the first pair, each with its own words), then the new ones, one pass over each point set: finite
# coordinates, and under a great-circle unit latitudes within the poles. `fn` names the caller, and `n1` and `n2` the
# point sets in the messages (a single point `x` is named without a row).
function _distcheck(fn, X1::AbstractMatrix, X2::AbstractMatrix, p, n1, n2)
    _checkmetric(p)
    if size(X1, 1) > 0 && size(X2, 1) > 0
        _checkshape(@view(X1[first(axes(X1, 1)), :]), @view(X2[first(axes(X2, 1)), :]), _shapemetric(p))
    end
    gc = p isa Symbol
    for (X, n) in ((X1, n1), (X2, n2))
        where_(i) = n == "x" ? "`x`" : "row $i of `$n`"
        for i in axes(X, 1), j in axes(X, 2)
            v = X[i, j]
            (v isa Real && isfinite(v)) ||
                error("$fn: coordinates must be finite numbers; got $v in $(where_(i)).")
        end
        if gc && size(X, 2) == 2
            for i in axes(X, 1)
                -90 <= X[i, 2] <= 90 ||
                    error("$fn: latitude must be between -90 and 90; got $(X[i, 2]) in $(where_(i)).")
            end
        end
    end
    return nothing
end

# the kernel whose `_checkshape` the first pair meets in `_dists`: integers 1 and 2 and a great-circle unit; no other
# metric checks a shape
_shapemetric(p::Symbol) = _GC(p)
_shapemetric(p::Integer) = p == 1 ? _L1() : p == 2 ? _L2() : nothing
_shapemetric(p) = nothing

# The metric from `p` and its synonym `unit` (default: Euclidean). `fn` and `pname` name the caller and its
# metric argument in the messages (`ala` passes its own, A5).
function _metric(p, unit; fn = :dists, pname = :p)
    p === nothing || unit === nothing ||
        throw(ArgumentError("$fn: pass the metric as `$pname` or as `unit`, not both."))
    unit === nothing && return p === nothing ? 2 : p
    unit isa Symbol ||
        throw(ArgumentError("$fn: `unit` must be :mi, :km or :rad (got $(repr(unit)))."))
    return unit
end

# =============================================================================
# The metric kernel (A5): the distance between two points under a metric resolved once per call. `dists`
# (through `_dists`), `ala`'s locate step and, through `dists`, `dgca` and `lonlat2loc` use it. The metric is a
# type, so each call's loop is compiled for its metric; the per-pair function checks nothing and allocates
# nothing, and the caller checks the shapes once (`_checkshape`). Each metric's arithmetic is the one it had
# before, operation for operation, so every distance is bit-identical (`===`) to v0.3.0's
# (`tools/v0_3_1/kernel_identity.jl`): d1's and d2's per-pair `sum` and `dists`' `maximum` and lₚ sums reduce an
# array shorter than 16 left to right (Base's `_mapreduce`), which the loops below repeat with `sum`'s own
# operators; a point of 16 or more coordinates, or none, takes the old array expression itself.
# =============================================================================

struct _L1 end                                  # rectilinear: d1's arithmetic
struct _L2 end                                  # Euclidean: d2's arithmetic
struct _Linf end                                # Chebychev: `dists`' maximum(abs, Δ)
struct _Lp{T<:Real,S}                           # general lₚ: `dists`' (Σ|Δ|ᵖ)^(1/p)
    p::T
    invp::S                                     # 1 / p, the value each pair computed
end
_Lp(p::Real) = _Lp(p, 1 / p)
struct _GC                                      # great circle: dgc's arithmetic, in `unit`
    unit::Symbol
end

const _SHORT = 16                               # Base reduces an array shorter than this left to right

@inline function _pointdist(x, y, ::_L1)
    n = length(x)
    if 0 < n < _SHORT
        @inbounds begin
            i, j = firstindex(x), firstindex(y)
            a = abs(x[i] - y[j])
            n == 1 && return float(Base.reduce_first(Base.add_sum, a))
            s = Base.add_sum(a, abs(x[i + 1] - y[j + 1]))
            for t in 2:(n - 1)
                s = Base.add_sum(s, abs(x[i + t] - y[j + t]))
            end
            return float(s)
        end
    end
    return float(sum(abs.(x .- y)))
end

@inline function _pointdist(x, y, ::_L2)
    n = length(x)
    if 0 < n < _SHORT
        @inbounds begin
            i, j = firstindex(x), firstindex(y)
            a = (x[i] - y[j])^2
            n == 1 && return sqrt(Base.reduce_first(Base.add_sum, a))
            s = Base.add_sum(a, (x[i + 1] - y[j + 1])^2)
            for t in 2:(n - 1)
                s = Base.add_sum(s, (x[i + t] - y[j + t])^2)
            end
            return sqrt(s)
        end
    end
    return sqrt(sum((x .- y).^2))
end

@inline function _pointdist(x, y, k::_Lp)
    n, p = length(x), k.p
    if 0 < n < _SHORT
        @inbounds begin
            i, j = firstindex(x), firstindex(y)
            a = abs(x[i] - y[j])^p
            n == 1 && return Base.reduce_first(Base.add_sum, a)^k.invp
            s = Base.add_sum(a, abs(x[i + 1] - y[j + 1])^p)
            for t in 2:(n - 1)
                s = Base.add_sum(s, abs(x[i + t] - y[j + t])^p)
            end
            return s^k.invp
        end
    end
    return sum(abs.(x .- y) .^ p)^k.invp
end

@inline function _pointdist(x, y, ::_Linf)
    n = length(x)
    if 0 < n < _SHORT
        @inbounds begin
            i, j = firstindex(x), firstindex(y)
            a = abs(x[i] - y[j])
            n == 1 && return Base.reduce_first(max, a)
            s = max(a, abs(x[i + 1] - y[j + 1]))
            for t in 2:(n - 1)
                s = max(s, abs(x[i + t] - y[j + t]))
            end
            return s
        end
    end
    return maximum(abs, x .- y)
end

@inline _pointdist(x, y, k::_GC) = _gcunit(_haversine(x, y), k.unit)

# The shape check, once per call, with the error the first pair raised before (d1's and d2's own, dgc's).
_checkshape(x, y, ::_L1) = _samepoint(x, y, :d1)
_checkshape(x, y, ::_L2) = _samepoint(x, y, :d2)
_checkshape(x, y, ::_GC) = (length(x) == length(y) == 2 || error("Inputs must have length 2."); nothing)
_checkshape(x, y, ::Union{_Lp,_Linf}) = nothing  # equal lengths: `_dists` sends any other pair to `_dists_broadcast`
_checkshape(x, y, ::Nothing) = nothing             # a metric with no shape check of its own

# The metric `p` is one `_dists` computes: a great-circle unit, or a number at least 1 (an integer is read as the float
# `_dists` passes on, so the words are the ones v0.3.2 raised). Any other value reaches `_dists` and its method error.
_checkmetric(p::Symbol) = (p ∈ (:mi, :km, :rad) || error("Geographic distance requires p ∈ [:mi, :km, :rad]"); nothing)
_checkmetric(p::Integer) = (p == 1 || p == 2 || _checkmetric(float(p)); nothing)
_checkmetric(p::Real) = (p >= 1 || error("dists: lₚ metric requires p ≥ 1 (got $p); p<1 is not a metric."); nothing)
_checkmetric(p) = nothing

# The distance matrix of the rows of X1 against those of X2 under the resolved metric `k`.
function _distmatrix(X1::AbstractMatrix, X2::AbstractMatrix, k)
    D = Matrix{Float64}(undef, size(X1, 1), size(X2, 1))
    isempty(D) && return D
    _checkshape(@view(X1[first(axes(X1, 1)), :]), @view(X2[first(axes(X2, 1)), :]), k)
    @inbounds for j in axes(X2, 1), i in axes(X1, 1)
        D[i, j] = _pointdist(@view(X1[i, :]), @view(X2[j, :]), k)
    end
    return D
end

# Euclidean, the default
_dists(X1::AbstractMatrix, X2::AbstractMatrix, ::Nothing) = _dists(X1, X2, 2)

# Integer p: Manhattan (p=1), Euclidean (p=2), any other integer the general lₚ metric (N19)
function _dists(X1::AbstractMatrix, X2::AbstractMatrix, p::Integer)
    if p == 1
        return _distmatrix(X1, X2, _L1())
    elseif p == 2
        return _distmatrix(X1, X2, _L2())
    else
        return _dists(X1, X2, float(p))
    end
end

# Symbol p: Geographic distance
function _dists(X1::AbstractMatrix, X2::AbstractMatrix, p::Symbol)
    _checkmetric(p)
    return _distmatrix(X1, X2, _GC(p))
end

# Real p (incl. Inf): general lₚ metric. p=Inf → Chebychev; finite p ≥ 1 → (Σ|Δ|ᵖ)^(1/p).
# Integer p (1, 2 and the rest) dispatches to the more specific method above; Symbol p is a distinct
# type, so this method never captures the geographic cases — dispatch stays unambiguous.
function _dists(X1::AbstractMatrix, X2::AbstractMatrix, p::Real)
    _checkmetric(p)
    size(X1, 2) == size(X2, 2) || return _dists_broadcast(X1, X2, p)
    return _distmatrix(X1, X2, isinf(p) ? _Linf() : _Lp(p))
end

# Point sets of different dimensions under the general metric: each pair's difference is broadcast, as before
# the kernel, so a 1-column set against a k-column one still gives what it gave and any other pair of shapes
# raises broadcasting's DimensionMismatch.
function _dists_broadcast(X1::AbstractMatrix, X2::AbstractMatrix, p::Real)
    D = Matrix{Float64}(undef, size(X1, 1), size(X2, 1))
    if isinf(p)
        @inbounds for j in axes(X2, 1), i in axes(X1, 1)
            D[i, j] = maximum(abs, @view(X1[i, :]) .- @view(X2[j, :]))
        end
    else
        @inbounds for j in axes(X2, 1), i in axes(X1, 1)
            Δ = @view(X1[i, :]) .- @view(X2[j, :])
            D[i, j] = sum(abs.(Δ) .^ p)^(1 / p)
        end
    end
    return D
end

# The mean distance from the centroid of a disk of area `a` to a uniformly random point in it:
# radius r = √(a/π), mean distance (2/3) r. The one constant behind `dgca`'s floor and
# `loc2lonlat`'s `GC_UNCERT` (R2/S3), in the units whose square is the unit of `a`.
_mean_zone_distance(a) = (2 / 3) * sqrt(a / π)

# Lecture 2.5's @eq-daemp (2-loc-5.qmd:1307-1314): the average distance from a point at distance `d` from the centroid
# of a disk of radius `r` to the points of the disk, fitted by regression to simulated data. The branch test is
# ise754/dagg.m's, `d < r` the first case and `d = r` the second, so the value steps from 546r/480 just below r to
# 26r/23 at r (X8, MakePlan D8). A disk of no area is a point: the distance itself (the second case is 0/0 at d = 0).
function _daemp(d::Real, r::Real)
    d < r && return 2r/3 + d/48 + 9d^2/(20r)
    r == 0 && return float(d)
    return d + 3r^2/(23d)
end

# Lecture 2.5's @eq-da2dmax is `method = :max` and its @eq-daemp is `method = :empirical`, fitted by regression to
# simulated data (X8; the keyword and its values provisional, D7); the one-point method is A5. Lecture 2.5 runs
# `Da = dgca(P, P, z.ALAND)` and Lecture 2.6 each ZIP code's distance as `dgca(XDC[i:i, :], XZ[j:j, :], [a])[1]`.
"""
    dgca(X, Xa, a; unit=:mi, method=:max) -> Matrix{Float64}
    dgca(x, Xa, a; unit=:mi, method=:max) -> Vector{Float64}

Area-adjusted great-circle distance matrix between new-facility/point set `X` and
demand-point set `Xa`, each demand point standing for a region of area `aⱼ` taken as a disk of the same area. With
`method = :max`, the default, each distance is floored by the mean centroid-to-random-point distance of the disk
(`method = :max`'s floor); with `method = :empirical` it is the empirical average distance to the disk's points.
For a single point `x`, a vector `[lon, lat]`, the length-m vector of its area-adjusted distances to the rows of `Xa`:
the row `dgca(reshape(x, 1, :), Xa, a)`, by either method.

# Formulation
For points ``X = \\{X_i\\}_{i=1}^n`` and demand points ``Xa = \\{Xa_j\\}_{j=1}^m`` with
land areas ``a_j \\ge 0``, radius ``r_j = \\sqrt{a_j/\\pi}`` and ``d_{ij} = d_{gc}(X_i, Xa_j)``, `method = :max` is

```math
D^{aa}_{ij} \\;=\\; \\max\\!\\left\\{\\, d_{gc}(X_i, Xa_j),\\;\\; \\tfrac{2}{3}\\sqrt{a_j/\\pi}\\,\\right\\},
\\qquad i = 1..n,\\; j = 1..m .
```

The floor ``\\tfrac{2}{3}\\sqrt{a_j/\\pi}`` is the mean distance from the centroid to a
uniformly random point in a disk of area ``a_j`` (radius ``r_j=\\sqrt{a_j/\\pi}``, mean
centroid distance ``\\tfrac{2}{3}r_j``). It represents the intra-zone travel a demand
point still incurs when a facility is placed at its geographic center.

`method = :empirical` (fitted by regression to simulated data) is

```math
D^{aa}_{ij} \\;=\\;
\\begin{cases}
\\dfrac{2 r_j}{3} + \\dfrac{d_{ij}}{48} + \\dfrac{9 d_{ij}^{2}}{20 r_j}, & d_{ij} < r_j, \\\\[1ex]
d_{ij} + \\dfrac{3 r_j^{2}}{23 d_{ij}}, & \\text{otherwise},
\\end{cases}
```

the average distance from ``X_i`` to all the points of the disk: ``\\tfrac{2}{3} r_j`` at its centroid, as the floor
is, and more than ``d_{ij}`` outside it, where a facility still pays for the region's spread. The branch test is the
fitted formula's own, ``d < r``, so at ``d = r`` the value is ``26r/23``, a step of about 0.6% down from its limit
``546r/480 = 1.1375r`` just below, which belongs to the fitted formula. The default is `method = :max`, since the disk
that stands for the region is the binding approximation; `method = :empirical` is for the occasions that warrant it.

**No circuity:** the raw ``D^{aa}`` is returned; any circuity factor is applied by the
caller. Degenerate ``a_j = 0`` gives floor ``0``, so ``D^{aa}_{ij} = d_{gc}``, by either method.

# Arguments
- `X`: n×2 matrix of points (LON, LAT).
- `Xa`: m×2 matrix of demand points (LON, LAT).
- `a`: length-m vector of demand-point areas, in the areal unit whose square root matches
  `unit` (e.g. mi² for `unit=:mi`).
- `unit`: distance/area unit — `:mi` (default), `:km`, or `:rad`.
- `method`: `:max` (default) or `:empirical`, as above.

# Assumes
- One area for each row of `Xa`. Refused with an error otherwise.
- Areas are non-negative. Refused with an error otherwise, NaN included.
- Areas are finite. Refused with an error otherwise: an area of `Inf` would floor its whole column at `Inf`.
- `method` is `:max` or `:empirical`. Refused with an `ArgumentError` otherwise.
- `unit` is `:mi`, `:km` or `:rad`. Refused with an error otherwise.
- Coordinates are finite numbers, and each latitude is between -90 and 90. Refused with an error otherwise, naming the
  first row that holds a value that is not.
- A zero area has no floor: the distance itself. Not checked: a stated meaning.
- Each area is in the square of `unit` (mi² for `:mi`). Not checked: a number carries no unit.
- The columns are longitude then latitude. Not checked: a swapped pair of columns is a valid pair of columns.

# Returns
- `D`: n×m matrix where `D[i,j] = max(dgc(X[i,:], Xa[j,:]; unit), (2/3)√(a[j]/π))`, or with `method = :empirical`
  the empirical formula above at that distance and `r = √(a[j]/π)`.

# Example
Points as (LON, LAT) rows and an area in mi² for each demand point. Here two facilities and two demand points, with areas illustrative rather than
census values, chosen so that one distance is floored (rounded for a stable doctest). The
floor of the 5,000 mi² disk is ``\\tfrac{2}{3}\\sqrt{5000/\\pi} = 26.6`` mi, which exceeds
Raleigh's great-circle distance to Durham (20.6 mi) and is below Charlotte's (121.0 mi), so
Raleigh to Durham is the only entry raised to the floor:

```jldoctest
X  = [-78.64 35.78; -80.84 35.23]     # Raleigh, Charlotte
Xa = [-79.79 36.07; -78.90 35.99]     # Greensboro, Durham
a  = [0.0, 5000.0]                    # Durham floored by a 5,000 mi² disk
round.(dgca(X, Xa, a); digits=1)      # 2×2 raw distances (no circuity); Durham's 20.6 is raised to 26.6

# output

2×2 Matrix{Float64}:
 67.4   26.6
 82.7  121.0
```

One point at a time, as when each ZIP code's distance from its plant is measured: Raleigh's distances to the same
two demand points are the first row above.

```jldoctest
Xa = [-79.79 36.07; -78.90 35.99]     # Greensboro, Durham
round.(dgca([-78.64, 35.78], Xa, [0.0, 5000.0]); digits=1)

# output

2-element Vector{Float64}:
 67.4
 26.6
```

The empirical distance on the same points: Raleigh lies inside Durham's disk (radius ``\\sqrt{5000/\\pi} = 39.9``
mi), so its 20.6 mi becomes the first case's 31.8 mi, and Charlotte, outside it, pays 1.7 mi more than its 121.0 mi
for the disk's spread; Greensboro's area is zero, so its distances are unchanged:

```jldoctest
X  = [-78.64 35.78; -80.84 35.23]     # Raleigh, Charlotte
Xa = [-79.79 36.07; -78.90 35.99]     # Greensboro, Durham
round.(dgca(X, Xa, [0.0, 5000.0]; method = :empirical); digits=1)

# output

2×2 Matrix{Float64}:
 67.4   31.8
 82.7  122.7
```

See also: [`dgc`](@ref), [`dists`](@ref)

# Extended help
The empirical formula's branch test is that of the MATLAB `dagg.m`'s, `d < r`.
"""
function dgca(X::AbstractMatrix, Xa::AbstractMatrix, a::AbstractVector; unit=:mi, method=:max)
    _dgcacheck(X, Xa, a, unit, method, "X")
    return _dgca(X, Xa, a, unit, method)
end

# the body as v0.3.2 had it, after the checks of `_dgcacheck`
function _dgca(X, Xa, a, unit, method)
    D = _dists(X, Xa, unit)                      # n×m great-circle distances
    if method === :empirical                     # the empirical average distance at each distance (X8)
        return _daemp.(D, reshape(sqrt.(a ./ π), 1, :))
    end
    floors = _mean_zone_distance.(a)             # length-m floor per demand point
    return max.(D, reshape(floors, 1, :))
end

# The checks, v0.3.2's three first and in its order (one area for each row of `Xa`, non-negative areas, a known
# `method`), then the new ones: finite areas, a `unit` that is a great-circle unit (a number would read as the planar
# metric `p` of `dists`), and the coordinates and latitudes of both point sets, as `dists` checks them. `nX` names `X`
# in a message: `"x"` for a single point.
function _dgcacheck(X, Xa, a, unit, method, nX)
    size(Xa, 1) == length(a) || error("dgca: length(a) must equal the number of rows in Xa.")
    all(a .>= 0) || error("dgca: areas a must be nonnegative.")
    (method === :max || method === :empirical) ||
        throw(ArgumentError("dgca: `method` is :max (the default) or :empirical; got $(repr(method))"))
    for (j, v) in enumerate(a)
        isfinite(v) || error("dgca: areas `a` must be finite; got $v at $j.")
    end
    unit isa Symbol || error("dgca: `unit` must be :mi, :km or :rad; got $(repr(unit)).")
    _distcheck("dgca", X, Xa, unit, nX, "Xa")
    return nothing
end

# A5: one point against the demand points, a vector of distances (as `dists(x, X2)` is, S15).
function dgca(x::AbstractVector, Xa::AbstractMatrix, a::AbstractVector; unit=:mi, method=:max)
    X = reshape(x, 1, :)
    _dgcacheck(X, Xa, a, unit, method, "x")
    return vec(_dgca(X, Xa, a, unit, method))
end
