# =============================================================================
# Inventory measures (E1): the Poisson measures of Lecture 6.2's base-stock and reorder-point models and
# Lecture 6.3's arrival process. Each body is the lecture's definition in the lecture's operation order, so a
# call returns exactly (`==`) what the lecture's inline definition returns. Declared `public`, not exported
# (D10): each is a port whose body is a lecture's lesson, so a lecture's own definition of the name, made after
# `using Logjam`, does not collide with it.
# =============================================================================

# The checks of v0.3.3 (CR 66): each public method refuses an input no reading of the argument admits, once per call;
# a body that another method calls goes through its unchecked form (`_poissoncdf`, `_pi0`, `_qbar`).
_nonneg_whole(x) = x isa Real && isinteger(x) && x >= 0
_pos_whole(x) = x isa Real && isinteger(x) && x >= 1
_nonneg_finite(x) = x isa Real && isfinite(x) && x >= 0

# The sum starts at e^-μ, which is a normal floating-point number only up to a limit of μ's type, 708.3964185322641
# for a Float64 μ. Above it the first term underflows, losing bits and then becoming zero (above about 745), and every
# later term carries its error, so the result is wrong without a sign: `poissoncdf(800, 800)` was 0.0, against about
# 0.51. Against the same sum in BigFloat the relative error is within 6e-15 up to the limit, 3e-12 at 720, 3e-3 at 740
# and 0.75 at 745. A μ whose e^-μ is not a floating-point number (a type with no smallest normal number) is not checked.
_poisson_starts(μ) = (p = exp(-μ); !(p isa AbstractFloat) || p >= floatmin(p))

# the largest μ of the floating-point type `T` whose e^-μ is normal, for the message (708.3964185322641 for Float64)
function _poisson_mumax(T)
    m = -log(floatmin(T))
    while exp(-m) < floatmin(T)
        m = prevfloat(m)
    end
    return m
end

# the refusal, in the name `fn` of the public method that refuses
function _poisson_toolarge(fn, μ)
    lim = _poisson_mumax(typeof(exp(-μ)))
    error("$fn: `μ` must be at most $lim, above which e^-μ, the sum's first term, underflows; got $μ.")
end

# Lecture 6.2's @eq-poisson-lt; mu = r_a t_e. Lecture 6.2 defines it (Code block 9) and Lecture 6.3 repeats it (Code
# block 16); this is that definition. Reproduces `POISSON.DIST(j, μ, TRUE)` of the ISE 453 F25 spreadsheet
# `Inventory.xlsx`, sheets [BS Pois] and [RP Pois], column B. Its example is Lecture 6.2's Ex. 2.
"""
    Logjam.poissoncdf(j, μ) -> Float64

``F(j; μ) = \\Pr(D_L ≤ j)``, the probability of `j` or fewer demands during a lead time when the demand
during a lead time, ``D_L``, is Poisson with mean `μ` (``μ = r_a t_e``, the arrival rate times the lead time).

The terms are summed one at a time, each probability from the one before it,
``\\Pr(D_L = ℓ) = \\Pr(D_L = ℓ - 1) \\, μ/ℓ``, starting from ``\\Pr(D_L = 0) = e^{-μ}``, as is done by hand, so no
factorial is ever formed.

# Arguments
- `j`: the number of demands, `0, 1, 2, ...`.
- `μ`: the mean demand during a lead time.

# Assumes
- `j` is a non-negative finite number. Refused with an error otherwise.
- A fractional `j` is read as its floor: `poissoncdf(2.5, μ)` is ``F(2; μ)``, which is the distribution function's
  own value at 2.5. Not checked: a stated meaning.
- `μ` is a non-negative finite number. Refused with an error otherwise.
- `μ` is at most 708.3964185322641, above which ``e^{-μ}``, the sum's first term, underflows: it loses precision and
  then becomes zero (above about 745), and the sum with it. Refused with an error otherwise. That is the limit for a
  `Float64` `μ`; another floating-point type has its own (87.33654 for a `Float32`).

# Example
Six demands a period and a lead time of 1/8 period, so `μ = 0.75`:

```jldoctest
julia> round(Logjam.poissoncdf(3, 0.75); digits = 5)
0.99271
```

# Notes
- Agrees with Excel's `POISSON.DIST(j, μ, TRUE)`.
"""
function poissoncdf(j, μ)
    (j isa Real && !isnan(j) && 0 <= j < Inf) ||
        error("poissoncdf: `j` must be a non-negative number; got $j.")
    _nonneg_finite(μ) || error("poissoncdf: `μ` must be a non-negative finite number; got $μ.")
    _poisson_starts(μ) || _poisson_toolarge("poissoncdf", μ)
    return _poissoncdf(j, μ)
end

# the body as v0.3.2 had it, for the callers that have checked their arguments (`pi0`, `qbar`)
function _poissoncdf(j, μ)
    pℓ = exp(-μ)                  # Pr(D_L = 0)
    F = pℓ                        # F(0; μ)
    for ℓ in 1:j
        pℓ *= μ/ℓ                 # Pr(D_L = ℓ), from Pr(D_L = ℓ - 1)
        F += pℓ                   # F(ℓ; μ), from F(ℓ - 1; μ)
    end
    return F
end

# Lecture 6.2's @eq-bs-pi0. Reproduces column C of [BS Pois] in the ISE 453 F25 spreadsheet `Inventory.xlsx`, one minus
# column B. Lecture 6.2 defines it in the implementation of its base-stock model for Poisson demand, and Lecture 6.3
# repeats it in its make-to-stock model; this is that definition, with `poissoncdf` as F(j; mu). Its example is
# Lecture 6.2's Ex. 3(a).
"""
    Logjam.pi0(qmax, μ) -> Float64

``π_0(q_{\\max}) = \\Pr(D_L ≥ q_{\\max}) = 1 - F(q_{\\max} - 1; μ)``, the fraction of demand out of stock in a
base-stock system with a maximum of `qmax` units, Poisson demand and a constant lead time: the probability that a
demand finds no unit on hand, by PASTA the fraction of the time with none on hand. With `qmax = 0` nothing is ever on
hand, so ``π_0 = 1``, set directly.

# Arguments
- `qmax`: the maximum inventory level ``q_{\\max}``, `0, 1, 2, ...`.
- `μ`: the mean demand during a lead time (``r_a t_e``).

# Assumes
- `qmax` is a non-negative whole number; `3.0` counts as 3. Refused with an error otherwise.
- `μ` is a non-negative finite number. Refused with an error otherwise.
- With `qmax` at least 1, `μ` is at most 708.3964185322641, above which ``e^{-μ}``, the first term of
  ``F(q_{\\max} - 1; μ)``, underflows and the sum loses its precision, as in `Logjam.poissoncdf`. Refused with an
  error otherwise. That is the limit for a `Float64` `μ`; another floating-point type has its own.
- `qmax = 0` gives 1: with no stock every demand finds none, whatever `μ`. Not checked: a stated meaning.
- Far in the tail the result is `0` or `-2.2e-16`, as the formula gives in floating point when
  ``F(q_{\\max} - 1; μ)`` rounds to one or a unit in the last place above it. Not checked: a stated meaning.

# Example
A lead-time mean of 0.75 and a maximum of 3 units:

```jldoctest
julia> round(Logjam.pi0(3, 0.75); digits = 5)
0.04051
```

# Notes
- One minus the value of Excel's `POISSON.DIST(qmax - 1, μ, TRUE)`.
- `Logjam.pi0(qo, qmin, μ)` is the reorder-point measure.
"""
function pi0(qmax, μ)
    _nonneg_whole(qmax) || error("pi0: `qmax` must be a non-negative whole number; got $qmax.")
    _nonneg_finite(μ) || error("pi0: `μ` must be a non-negative finite number; got $μ.")
    qmax == 0 || _poisson_starts(μ) || _poisson_toolarge("pi0", μ)
    return _pi0(qmax, μ)
end

# the body as v0.3.2 had it, for the callers that have checked their arguments
_pi0(qmax, μ) = qmax == 0 ? 1.0 : 1 - _poissoncdf(qmax - 1, μ)

# Lecture 6.2's @eq-bs-qbar. Reproduces column D of [BS Pois] in the ISE 453 F25 spreadsheet `Inventory.xlsx`, the
# running sum of column B, and column D of [RP Pois], the safety stock at an order point of qmax. Lecture 6.2 defines it in
# the implementation of its base-stock model for Poisson demand, and Lecture 6.3 repeats it in its make-to-stock model.
# Its example is Lecture 6.2's Ex. 3(a).
"""
    Logjam.qbar(qmax, μ) -> Float64

``\\bar q(q_{\\max}) = \\mathbb{E}[(q_{\\max} - D_L)^+] = \\sum_{j = 0}^{q_{\\max} - 1} F(j; μ)``, the average
inventory on hand in a base-stock system with a maximum of `qmax` units, Poisson demand and a constant lead time:
the expected units of ``q_{\\max}`` left after the demand during a lead time.

# Arguments
- `qmax`: the maximum inventory level ``q_{\\max}``, `0, 1, 2, ...`.
- `μ`: the mean demand during a lead time (``r_a t_e``).

# Assumes
- `qmax` is a non-negative whole number; `3.0` counts as 3. Refused with an error otherwise.
- `μ` is a non-negative finite number. Refused with an error otherwise.
- With `qmax` at least 1, `μ` is at most 708.3964185322641, above which ``e^{-μ}``, the first term of each
  ``F(j; μ)``, underflows and the sum loses its precision, as in `Logjam.poissoncdf`. Refused with an error
  otherwise. That is the limit for a `Float64` `μ`; another floating-point type has its own.
- `qmax = 0` gives `0.0`: nothing is on hand, whatever `μ`. Not checked: a stated meaning.

# Example
A lead-time mean of 0.75 and a maximum of 3 units:

```jldoctest
julia> round(Logjam.qbar(3, 0.75); digits = 5)
2.2585
```

# Notes
- The running sum of `POISSON.DIST(j, μ, TRUE)` in Excel.
- `Logjam.qbar(qo, qmin, μ)` is the reorder-point measure.
"""
function qbar(qmax, μ)
    _nonneg_whole(qmax) || error("qbar: `qmax` must be a non-negative whole number; got $qmax.")
    _nonneg_finite(μ) || error("qbar: `μ` must be a non-negative finite number; got $μ.")
    qmax == 0 || _poisson_starts(μ) || _poisson_toolarge("qbar", μ)
    return _qbar(qmax, μ)
end

# the body as v0.3.2 had it, for the callers that have checked their arguments
_qbar(qmax, μ) = sum(_poissoncdf(j, μ) for j in 0:qmax-1; init = 0.0)

# Lecture 6.2's @eq-rp-pi0. [RP Pois] in the ISE 453 F25 spreadsheet `Inventory.xlsx` tabulates the cycle form
# 1 - F(qmin; mu) (Lecture 6.2's @eq-rp-cycle), which is the first term of this average and equals it at qo = 1 (its
# column C). Lecture 6.2 explains why its model averages instead. Lecture 6.2 defines it as `pi0rp` in the
# implementation of its reorder-point model for Poisson demand; this is that definition, a method of `pi0`. Its
# example is Lecture 6.2's Ex. 7.
"""
    Logjam.pi0(qo, qmin, μ) -> Float64

``π_0(q_o, q_{\\min}) = \\frac{1}{q_o} \\sum_{ℓ = 1}^{q_o} π_0(q_{\\min} + ℓ)``, the fraction of demand out of stock
in a reorder-point system that orders `qo` units when the inventory position falls to `qmin`, Poisson demand and a
constant lead time: base stock's ``π_0`` averaged over the levels ``q_{\\min} + 1`` to ``q_{\\min} + q_o`` the
inventory position passes through.

At `qo = 1` it is base stock's at ``q_{\\max} = q_{\\min} + 1``, `Logjam.pi0(qmin + 1, μ)`.

# Arguments
- `qo`: the order quantity ``q_o``, `1, 2, ...`.
- `qmin`: the order point ``q_{\\min}``, `0, 1, 2, ...`.
- `μ`: the mean demand during a lead time (``r_a t_e``).

# Assumes
- `qo` is a positive whole number; `5.0` counts as 5. Refused with an error otherwise.
- `qmin` is a non-negative whole number. Refused with an error otherwise; an order point below zero, which a
  backorder model could read, is not computed.
- `μ` is a non-negative finite number. Refused with an error otherwise.
- `μ` is at most 708.3964185322641, above which ``e^{-μ}``, the first term of each base-stock sum, underflows and the
  sum loses its precision, as in `Logjam.poissoncdf`. Refused with an error otherwise. That is the limit for a
  `Float64` `μ`; another floating-point type has its own.

# Example
Ordering 5 units at an order point of 2, with a lead-time mean of 0.75:

```jldoctest
julia> round(Logjam.pi0(5, 2, 0.75); digits = 5)
0.0098

julia> Logjam.pi0(1, 2, 0.75) == Logjam.pi0(3, 0.75)
true
```

# Notes
- The cycle form ``1 - F(q_{\\min}; μ)`` is the first term of this average and equals it at `qo = 1`. The average
  is used because the cycle form overstates the fraction of demand lost: at `qo = 1` the average is base stock's.
"""
function pi0(qo, qmin, μ)
    _pos_whole(qo) || error("pi0: `qo` must be a positive whole number; got $qo.")
    _nonneg_whole(qmin) || error("pi0: `qmin` must be a non-negative whole number; got $qmin.")
    _nonneg_finite(μ) || error("pi0: `μ` must be a non-negative finite number; got $μ.")
    _poisson_starts(μ) || _poisson_toolarge("pi0", μ)
    return sum(_pi0(qmin + ℓ, μ) for ℓ in 1:qo)/qo
end

# Lecture 6.2's @eq-rp-qbar. [RP Pois] in the ISE 453 F25 spreadsheet `Inventory.xlsx` tabulates the cycle form, safety
# stock plus half an order, qbar(qmin) + qo/2 (Lecture 6.2's @eq-rp-safety and @eq-rp-qbar-cycle; the safety stock is its
# column D, `qbar(qmin, mu)`). Lecture 6.2 explains why its model averages over the levels instead. Lecture 6.2 defines it
# as `qbarrp` in the implementation of its reorder-point model for Poisson demand; this is that definition, a method
# of `qbar`. Its example is Lecture 6.2's Ex. 7.
"""
    Logjam.qbar(qo, qmin, μ) -> Float64

``\\bar q(q_o, q_{\\min}) = \\frac{1}{q_o} \\sum_{ℓ = 1}^{q_o} \\bar q(q_{\\min} + ℓ)``, the average inventory on hand
in a reorder-point system that orders `qo` units when the inventory position falls to `qmin`, Poisson demand and a
constant lead time: base stock's ``\\bar q`` averaged over the levels ``q_{\\min} + 1`` to ``q_{\\min} + q_o`` the
inventory position passes through.

At `qo = 1` it is base stock's at ``q_{\\max} = q_{\\min} + 1``, `Logjam.qbar(qmin + 1, μ)`.

# Arguments
- `qo`: the order quantity ``q_o``, `1, 2, ...`.
- `qmin`: the order point ``q_{\\min}``, `0, 1, 2, ...`.
- `μ`: the mean demand during a lead time (``r_a t_e``).

# Assumes
- `qo` is a positive whole number; `5.0` counts as 5. Refused with an error otherwise.
- `qmin` is a non-negative whole number. Refused with an error otherwise; an order point below zero, which a
  backorder model could read, is not computed.
- `μ` is a non-negative finite number. Refused with an error otherwise.
- `μ` is at most 708.3964185322641, above which ``e^{-μ}``, the first term of each base-stock sum, underflows and the
  sum loses its precision, as in `Logjam.poissoncdf`. Refused with an error otherwise. That is the limit for a
  `Float64` `μ`; another floating-point type has its own.

# Example
Ordering 5 units at an order point of 2, with a lead-time mean of 0.75:

```jldoctest
julia> round(Logjam.qbar(5, 2, 0.75); digits = 5)
4.25198

julia> Logjam.qbar(1, 2, 0.75) == Logjam.qbar(3, 0.75)
true
```

# Notes
- The cycle form is the safety stock plus half an order, ``\\bar q(q_{\\min}) + q_o/2``, where the safety stock is
  `Logjam.qbar(qmin, μ)`. The average is used because at `qo = 1` the cycle form does not give base stock's average
  on hand, and the average does.
"""
function qbar(qo, qmin, μ)
    _pos_whole(qo) || error("qbar: `qo` must be a positive whole number; got $qo.")
    _nonneg_whole(qmin) || error("qbar: `qmin` must be a non-negative whole number; got $qmin.")
    _nonneg_finite(μ) || error("qbar: `μ` must be a non-negative finite number; got $μ.")
    _poisson_starts(μ) || _poisson_toolarge("qbar", μ)
    return sum(_qbar(qmin + ℓ, μ) for ℓ in 1:qo)/qo
end

# Lecture 6.3's arrival process. Lecture 6.3 defines it (Code block 3) to simulate a day's queue; this is that
# definition, every draw taken from `rng`. The same seed gives the same arrivals as Lecture 6.3's definition.
"""
    Logjam.poissarr(lmb, n = 1; rng = Random.default_rng()) -> Vector{Float64}

The arrival times of a Poisson process, nonhomogeneous when its rate differs from period to period: arrivals are
generated at the peak rate, `maximum(lmb)`, by summing exponential interarrival times, and each arrival in period `i`
is kept with probability `lmb[i]/maximum(lmb)`, so the arrivals kept are a Poisson process at each period's own rate.

A quarter more interarrival times are drawn than the expected number of arrivals at the peak rate, and a
quarter more again whenever they do not reach the end of the last period.

# Arguments
- `lmb`: the arrival rate of each period, ``r_a(t)``; `lmb[i]` is the rate of period `i`, the interval
  `[i - 1, i)`. A scalar is one rate for all `n` periods.
- `n`: the number of periods, for a scalar `lmb` only (`n > 1` with a vector `lmb` is an error).
- `rng`: the random-number generator (any `AbstractRNG`) the exponential and uniform draws are taken from, as in
  `rng = Xoshiro(1)`. The default, the global stream, makes a call after `Random.seed!(s)` return the same arrivals
  after the same seed.

# Assumes
- `n > 1` only with a scalar `lmb`. Refused with an error otherwise.
- `lmb` holds at least one rate. Refused with an error otherwise.
- `n` is a positive finite number. Refused with an error otherwise.
- A fractional `n` with a scalar `lmb` is arrivals over ``[0, n)``. Not checked: a stated meaning.
- Each rate is a non-negative finite number. Refused with an error otherwise.
- At least one rate is positive: with every rate zero there is no arrival to place, and the call is refused with an
  error rather than returning an empty vector.

# Returns
- The arrival times, sorted, in `[0, n*length(lmb))`; those in `[i - 1, i)` are period `i`'s.

# Example
A shop open eight hours, at its hourly arrival rates:

```jldoctest
julia> using Random

julia> ra = [5, 7, 20, 32, 6, 15, 45, 12];

julia> t = Logjam.poissarr(ra; rng = Xoshiro(1));

julia> issorted(t) && all(0 .<= t .< 8)
true

julia> t == Logjam.poissarr(ra; rng = Xoshiro(1))
true
```

# Extended help
This follows the MATLAB `poissarr.m` of a nonstationary cycle-time model, in its shape; its `exprnd` and `rand` draws
are `randexp` and `rand` here, and its echo of the extension counter is dropped. On the same exponential and uniform
draws the two keep the same arrivals, at times that agree to a few units in the last place: Julia's `cumsum` adds
pairwise, MATLAB's in order.
"""
function poissarr(lmb, n = 1; rng::AbstractRNG = default_rng())
    # lmb = n-element vector of arrival rates, where lmb[i] is the rate
    #       for time period i
    #   n = number of periods, if scalar lmb
    #   t = vector of variates, where t[j] between [(i-1), i) correspond
    #       to period i arrivals
    if n > 1 && length(lmb) > 1
        error("\"n\" > 1 only for scalar \"lmb\".")
    end
    length(lmb) >= 1 || error("poissarr: `lmb` must hold at least one rate.")
    (n isa Real && isfinite(n) && n > 0) ||
        error("poissarr: `n` must be a positive number of periods; got $n.")
    lmax = nothing                  # the peak rate, `maximum(lmb)`, from the pass that checks each rate
    for (i, r) in enumerate(lmb)
        (r isa Real && isfinite(r) && r >= 0) ||
            error("poissarr: rates `lmb` must be non-negative and finite; got $r at $i.")
        lmax = lmax === nothing ? r : max(lmax, r)
    end
    lmax > 0 || error("poissarr: at least one rate in `lmb` must be positive.")
    t = cumsum(randexp(rng, ceil(Int, n*1.25*length(lmb)*lmax))/lmax)
    done = false
    while !done
        if t[end] > n*length(lmb)
            done = true
            t = t[t .< n*length(lmb)]
        else                        # extend by a quarter as many
            more = ceil(Int, n*0.25*length(lmb)*lmax)
            t = [t; t[end] .+ cumsum(randexp(rng, more)/lmax)]
        end
    end
    if !isempty(t) && length(lmb) > 1   # Thin if nonhomogeneous
        rnd = rand(rng, length(t))
        for i in 1:length(lmb)
            t[(i - 1 .<= t .< i) .& (rnd .> lmb[i]/lmax)] .= NaN
        end
        t = t[.!isnan.(t)]
    end
    return t
end
