# make_uscentract.jl -- Logjam's census-tract table, `uscentract()` (data/uscentract.csv and data/uscentract.jls), made
# from the U.S. Census Bureau's files: Logjam's processing of the tract data, so that a new Census release goes through
# the same steps (Logjam v0.3.2, PCV C2; MakePlan D2, D3 and D7, on the pattern of make_usplace.jl).
#
#   julia +1.12.6 --project=<repo> tools/data/make_uscentract.jl <raw-data directory> [<output directory>]
#
# INPUT, the one argument required: a directory holding the two files below (neither is committed; Logjam's copies
# are in makeLogjam/rawdata/). Each file's size and SHA-256 are checked before it is read; a file that differs is a
# stop. A new release is read by putting its files' names, sizes and SHA-256s in `INPUTS` (and its counts in
# `EXPECT`). The URLs are where the Census publishes each file; the script makes no network call.
#   1. 2020_Gaz_tracts_national.txt: U.S. Census Bureau, 2020 Gazetteer Files, Census Tracts (the tracts of the 2020
#      Census, the 50 states, the District of Columbia and Puerto Rico), tab-separated, the file in
#        https://www2.census.gov/geo/docs/maps-data/data/gazetteer/2020_Gazetteer/2020_Gaz_tracts_national.zip
#      17,249,982 bytes, SHA-256 de2919c751f9fe48834d95bd9a03b0f699af80aa2141ba0a289eb698643b3345. Only USPS, GEOID,
#      ALAND_SQMI and AWATER_SQMI are used.
#   2. CenPop2020_Mean_TR.txt: U.S. Census Bureau, 2020 Centers of Population by Census Tract (each tract's 2020
#      population and its mean center of population), comma-separated with a UTF-8 byte-order mark,
#        https://www2.census.gov/geo/docs/reference/cenpop2020/tract/CenPop2020_Mean_TR.txt
#      3,583,604 bytes, SHA-256 137d5b7bc8139a385c2022f54a9aca00ea56bc5ad81c936cf8134e977d50d2c5.
#
# THE STEPS, every step that made the table v0.3.1 ships (`git log data/uscentract.csv data/uscentract.jls`): the
# tract cells of makeLogjam/notebooks/makeAggDemandData_good.ipynb (cells 27 to 31, section "Census Tracks"), then the
# drop of the tracts without population, which no file recorded (D3a), then v0.2.8's change to this table:
#   1. the two files read as CSV.jl reads them (cell 27); the tract's GEOID in the population file is
#      STATEFP * 10^9 + COUNTYFP * 10^6 + TRACTCE, the Gazetteer's GEOID read as a number. (The notebook computes it
#      in Float64, `STATEFP*1e9 + ...`; every value is an integer below 2^53, so the Float64 and the Int64 keys are
#      the same numbers and join the same rows. The Int64 form is used here.) Neither file repeats a GEOID;
#   2. the files joined on GEOID (an inner join), with the columns `STFIP` (STATEFP), `COFIP` (COUNTYFP), `TRFIP`
#      (TRACTCE), `ST` (USPS), `LAT` (LATITUDE), `LON` (LONGITUDE), `POP` (POPULATION), `ALAND` (ALAND_SQMI) and
#      `AWATER` (AWATER_SQMI) (cell 27);
#   3. the rows with `STFIP` above 56 (Puerto Rico) dropped (cell 28). Every tract of the population file in the
#      states and the District of Columbia joins a Gazetteer tract (asserted): 84,414 rows;
#   4. `ISCUS`, whether the tract's center of population lies in `CUS_LIMITS`, ((-125, -65), (24, 50)), bounds
#      included (cell 29; census_common.jl's `iscus`);
#   5. the tracts whose `POP` is 0 dropped (D3a, his accept on card `d3tract`). No notebook cell or script records
#      this step. The evidence: the table the notebook wrote (cell 31's CSV and cell 33's .jls, committed at 364e27f,
#      2024-09-01) has the 84,414 rows of step 3, 566 of them with population 0; the .jls committed at 3ce0c23
#      (2026-03-06, "refresh data and notebook") is the first with 83,848, and no row of it has population 0; the
#      566 missing are exactly the tracts with population 0, and every other tract is present. v0.2.8's migration
#      kept that .jls's rows (it asserts the count) and wrote the CSV from it, so the CSV has had 83,848 rows since
#      v0.2.8 (measured by the v0.3.2 C2 builder, makeLogjam/plans/v0_3_2/measurements/c2/tract-history.log). It is
#      the `POP > 0` filter the notebook applies to the CBSA, CSA and three-digit ZIP tables. The script asserts that
#      the rows it drops are exactly the tracts of population 0 (566 of them) and that every other joined tract is
#      kept. The contrary case: the block-group table, make_uscenblkgrp.jl, keeps its 1,343 rows of population 0;
#      v0.3.2 leaves both tables as they were shipped;
#   6. `ST` a `Symbol`, and `LON` before `LAT` (v0.2.8, tools/migrate_census_lonfirst_v0_2_8.jl). The .jls's `ST` was
#      first made a `Symbol` at 8b568cb (2026-01-31); 3ce0c23's .jls had it as `String3` again, and v0.2.8 made it a
#      `Symbol`, as the committed .jls has it.
#
# THE ROW ORDER: ascending GEOID, that is by state, county and tract code. It is the order of both files, each of
# which the script asserts is in ascending GEOID order, so the inner join's order is the same whichever side leads;
# the join is made in the Gazetteer's order (`order = :left`) and the script asserts the result is in ascending GEOID.
#
# OUTPUT, to the repository's data/ (or to <output directory>, for a trial run; every v0.3.2 run is to a scratch
# directory):
#   - uscentract.csv, written by CSV.jl's writer: LF line endings, each float in the shortest form that reads back as
#     itself, no time stamp, so every run gives the same bytes;
#   - uscentract.jls: the CSV read back with the column types below (`ST` read as text and made a `Symbol`),
#     serialized; the script asserts that it is the table it built, value for value and column type for column type.
#     Logjam reads the .jls.
# Prints each input's and each output's SHA-256 and size, the counts of steps 3 and 5, and the run's time.
#
# Run at v0.3.2 (PCV C2, 2026-11-28; Julia 1.12.6, DataFrames 1.8.1, CSV 0.10.15), alone, to a scratch directory:
#   84,414 tracts of the states and DC joined (981 of Puerto Rico dropped); 566 of population 0 dropped, 83,848 kept;
#   uscentract.csv SHA-256 9e8ffc2234632cfcf7aebfce6f3c32030fa11ccea2cf2fc4deaae0fa5971f066 (83,848 rows,
#     4,822,885 bytes), byte for byte v0.3.1's data/uscentract.csv as git stores it (LF line endings; MakePlan D2);
#   uscentract.jls SHA-256 4259f9e3144c8e1726b8162fac501ec22872bb8b9e938341666b258a73cbad77 (5,702,690 bytes),
#     `isequal` to v0.3.1's column by column, with the same element types (a .jls is not a byte-identity target);
#   6.9 s from the script's start, 7.2 s wall with Julia's start-up (makeLogjam/plans/v0_3_2/measurements/c2/).
#   On Julia 1.13.4 the same two files, byte for byte.

const T0 = time()
include(joinpath(@__DIR__, "census_common.jl"))

const REPO = abspath(joinpath(@__DIR__, "..", ".."))
const DATA = joinpath(REPO, "data")

# file => (bytes, SHA-256)
const GAZ, CENPOP = "2020_Gaz_tracts_national.txt", "CenPop2020_Mean_TR.txt"
const INPUTS = Dict(
    GAZ    => (17_249_982, "de2919c751f9fe48834d95bd9a03b0f699af80aa2141ba0a289eb698643b3345"),
    CENPOP => (3_583_604, "137d5b7bc8139a385c2022f54a9aca00ea56bc5ad81c936cf8134e977d50d2c5"))

# the 2020 files' counts that steps 3 and 5 assert (a new release's are its own, set with INPUTS)
const EXPECT = (joined = 84_414, zeropop = 566)

# the columns of the table and their element types, as v0.3.1's .jls has them
# (makeLogjam/plans/v0_3_2/measurements/jls-types.tsv)
const COLUMNS = ["STFIP" => Int64, "COFIP" => Int64, "TRFIP" => Int64, "ST" => Symbol, "LON" => Float64,
                 "LAT" => Float64, "POP" => Int64, "ALAND" => Float64, "AWATER" => Float64, "ISCUS" => Bool]

isascending(v) = all(i -> v[i] < v[i+1], 1:length(v)-1)

function build(dir)
    gazp = checked(joinpath(dir, GAZ), INPUTS[GAZ]...)
    popp = checked(joinpath(dir, CENPOP), INPUTS[CENPOP]...)

    # 1. the two files (cell 27)
    df1 = DataFrame(CSV.File(gazp))
    df2 = DataFrame(CSV.File(popp))
    df2.GEOID = df2.STATEFP .* 10^9 .+ df2.COUNTYFP .* 10^6 .+ df2.TRACTCE
    eltype(df1.GEOID) == eltype(df2.GEOID) == Int64 || error("a GEOID column is not Int64")
    allunique(df1.GEOID) || error("the Gazetteer repeats a GEOID")
    allunique(df2.GEOID) || error("the population file repeats a GEOID")
    isascending(df1.GEOID) || error("the Gazetteer is not in ascending GEOID order")
    isascending(df2.GEOID) || error("the population file is not in ascending GEOID order")

    # 2. the join, in the Gazetteer's order (cell 27)
    df3 = innerjoin(df1, df2, on = :GEOID, order = :left)
    isascending(df3.GEOID) || error("the joined rows are not in ascending GEOID order")
    select!(df3, :STATEFP => :STFIP, :COUNTYFP => :COFIP, :TRACTCE => :TRFIP, :USPS => :ST,
            :LATITUDE => :LAT, :LONGITUDE => :LON, :POPULATION => :POP,
            :ALAND_SQMI => :ALAND, :AWATER_SQMI => :AWATER)

    # 3. the territories dropped (cell 28); every tract of the states and DC in the population file has joined
    nterr = drop_territories!(df3)
    nstates = count(df2.STATEFP .<= 56)
    nrow(df3) == nstates || error("$(nstates - nrow(df3)) tracts of the states and DC in $CENPOP do not join $GAZ")
    nrow(df3) == EXPECT.joined || error("$(nrow(df3)) tracts of the states and DC joined, not $(EXPECT.joined)")
    println("joined: ", nrow(df3), " tracts of the states and DC (every one of ", CENPOP, "'s); ", nterr,
            " of Puerto Rico dropped")

    # 4. ISCUS (cell 29)
    df3.ISCUS = iscus(df3.LON, df3.LAT)

    # 5. the tracts of population 0 dropped (D3a)
    all(>=(0), df3.POP) || error("a tract has a negative population")
    zero = df3.POP .== 0
    nzero, njoined = count(zero), nrow(df3)
    nzero == EXPECT.zeropop || error("$nzero tracts have population 0, not $(EXPECT.zeropop)")
    dropped = df3[zero, :]
    deleteat!(df3, zero)
    (all(==(0), dropped.POP) && nrow(dropped) == nzero) || error("a dropped tract has population")
    (nrow(df3) == njoined - nzero && all(>(0), df3.POP)) || error("a tract with population was dropped")
    println("population 0: ", nzero, " tracts dropped; ", nrow(df3), " kept, every other joined tract")

    # 6. v0.2.8: ST a Symbol, LON before LAT
    df3.ST = Symbol.(df3.ST)
    select!(df3, first.(COLUMNS))
    checkschema(df3, COLUMNS, "the table")
    return df3
end

function main(dir, out = DATA)
    runinfo()
    isdir(dir) || error("no directory $dir")
    isdir(out) || mkpath(out)
    df = build(dir)
    writetable(df, COLUMNS, out, "uscentract")
    println("time: ", round(time() - T0; digits = 1), " s")
    return nothing
end

length(ARGS) in (1, 2) || error("usage: make_uscentract.jl <raw-data directory> [<output directory>]")
main(ARGS...)
