# test_census_tables.jl -- the pair test of Logjam v0.3.2 (PCV C4; MakePlan D8): each census table's `.jls`, which its
# loader returns, is its CSV read back. For each of the seven tables that `tools/data/make_<table>.jl` makes
# (`uscounty`, `uscbsa`, `uscsa`, `uscentract`, `uscenblkgrp`, `uszcta5`, `uszcta3`):
#   1. the table the loader returns has the columns, in order, and the element types of v0.3.1's `.jls`, written below as
#      a literal (makeLogjam/plans/v0_3_2/measurements/jls-types.tsv, read from the committed `.jls` on Julia 1.12.6);
#   2. `data/<table>.csv`, read back as each script's write step reads it (CSV.jl, one task, those column types, a
#      `Symbol` column read as text and converted), has the same columns and element types;
#   3. the two are equal value for value (`isequal`), with the same column names and order and the same rows; the first
#      differing column and row are shown if they are not.
# The container is not compared: uscbsa's `IS_MSA` is a `BitVector` in the committed `.jls` and a `Vector{Bool}` read
# back, with the same element type and values. The pair is what the January 2026 fix of uszcta3 had to bring back
# together by hand: it changed the `.jls` (7c0265c), and its CSV followed in a commit of its own (e38d979).
# The scripts themselves are not run here: they read the Census files, which are outside the repository. Their runs
# are in v0.3.2's build record.

using Test
using Logjam
using DataFrames
using CSV

# each table, its loader, and its columns with their element types, as v0.3.1's .jls has them
const _CT_TABLES = [
    ("uscounty", uscounty,
     ["STFIP" => Int64, "COFIP" => Int64, "NAME" => CSV.String31, "ST" => Symbol, "LON" => Float64, "LAT" => Float64,
      "POP" => Int64, "ALAND" => Float64, "AWATER" => Float64, "CBSA" => Union{Missing, Int64}, "ISCUS" => Bool]),
    ("uscbsa", uscbsa,
     ["CBSA" => Int64, "NAME" => String, "LON" => Float64, "LAT" => Float64, "POP" => Int64, "ALAND" => Float64,
      "AWATER" => Float64, "IS_MSA" => Bool, "CSA" => Union{Missing, Int64}, "ISCUS" => Bool]),
    ("uscsa", uscsa,
     ["CSA" => Int64, "NAME" => String, "LON" => Float64, "LAT" => Float64, "POP" => Int64, "ALAND" => Float64,
      "AWATER" => Float64, "ISCUS" => Bool]),
    ("uscentract", uscentract,
     ["STFIP" => Int64, "COFIP" => Int64, "TRFIP" => Int64, "ST" => Symbol, "LON" => Float64, "LAT" => Float64,
      "POP" => Int64, "ALAND" => Float64, "AWATER" => Float64, "ISCUS" => Bool]),
    ("uscenblkgrp", uscenblkgrp,
     ["STFIP" => Int64, "COFIP" => Int64, "TRFIP" => Int64, "BGFIP" => Int64, "LON" => Float64, "LAT" => Float64,
      "POP" => Int64, "ALAND" => Float64, "AWATER" => Float64, "ISCUS" => Bool]),
    ("uszcta5", uszcta5,
     ["ZCTA5" => Int64, "LON" => Float64, "LAT" => Float64, "POP" => Int64, "ALAND" => Float64, "AWATER" => Float64,
      "ISCUS" => Bool, "STFIP" => Int64]),
    ("uszcta3", uszcta3,
     ["ZCTA3" => Int64, "LON" => Float64, "LAT" => Float64, "POP" => Int64, "ALAND" => Float64, "AWATER" => Float64,
      "ISCUS" => Bool, "STFIP" => Int64])]

_ct_lf(path) = (b = read(path); b[b .!= UInt8('\r')])          # the file as committed: a Windows checkout may add CRs
_ct_cols(df) = names(df) .=> eltype.(eachcol(df))

# the CSV read back as the scripts' write step reads it: one task, the .jls's column types, a Symbol column read as
# text and converted
function _ct_readback(path, cols)
    types = Dict{Symbol, Type}(Symbol(n) => (T === Symbol ? String : T) for (n, T) in cols)
    back = DataFrame(CSV.File(IOBuffer(_ct_lf(path)); ntasks = 1, types))
    for (n, T) in cols
        T === Symbol && hasproperty(back, n) && (back[!, n] = Symbol.(back[!, n]))
    end
    return back
end

# where `a` and `b` first differ (the columns, the row count, or the first column and row whose values differ), or
# `nothing`
function _ct_firstdiff(a, b)
    names(a) == names(b) || return (columns = names(a), expected = names(b))
    nrow(a) == nrow(b) || return (rows = nrow(a), expected = nrow(b))
    for n in names(b)
        x, y = a[!, n], b[!, n]
        isequal(x, y) && continue
        r = findfirst(i -> !isequal(x[i], y[i]), eachindex(y))
        return (column = n, row = r, csv = x[r], jls = y[r])
    end
    return nothing
end

@testset "[v0.3.2 D8] each census table's .jls is its CSV read back, with v0.3.1's element types" begin
    data = joinpath(pkgdir(Logjam), "data")
    for (name, loader, cols) in _CT_TABLES
        @testset "$name" begin
            df = loader()
            back = _ct_readback(joinpath(data, name * ".csv"), cols)
            @test _ct_cols(df) == cols                           # the .jls: columns, order, element types
            @test _ct_cols(back) == cols                         # the CSV read back: the same
            @test _ct_firstdiff(back, df) === nothing            # names, order, rows and every value
            @test isequal(back, df)
        end
    end
end
