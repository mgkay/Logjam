# make_uscounty.jl -- Logjam's county table, `uscounty()` (data/uscounty.csv and data/uscounty.jls), made from the U.S.
# Census Bureau's files: Logjam's processing of the county data, so that a new Census release goes through the same
# steps (Logjam v0.3.2, PCV C1; MakePlan D2, D6 and D7, on the pattern of make_usplace.jl).
#
#   julia +1.12.6 --project=<repo> tools/data/make_uscounty.jl <raw-data directory> [<output directory>]
#
# INPUT, the one argument required: a directory holding the three files below (none is committed; Logjam's copies are
# in makeLogjam/rawdata/). They are also the inputs of make_uscbsa.jl and make_uscsa.jl, so their names, sizes and
# SHA-256s are pinned once, in census_common.jl's `COUNTY_INPUTS`. Each file's size and SHA-256 are checked before any
# of them is read; a file that differs is a stop. A new release is read by putting its files' names, sizes and SHA-256s
# in `COUNTY_INPUTS`. The URLs are where the Census publishes each file; the script makes no network call.
#   1. 2020_Gaz_counties_national.txt: U.S. Census Bureau, 2020 Gazetteer Files, Counties (the counties and county
#      equivalents of the 2020 Census, the 50 states, the District of Columbia and Puerto Rico), tab-separated, the
#      file in
#        https://www2.census.gov/geo/docs/maps-data/data/gazetteer/2020_Gazetteer/2020_Gaz_counties_national.zip
#      647,629 bytes, SHA-256 0f309672a9aa8b1bd34cbcb62d84e7e1bdbb91ceb977f1cbc9d25ab85668c13f. Only USPS, GEOID,
#      ALAND_SQMI and AWATER_SQMI are used. The notebook read 2020_Gaz_counties_national.csv, a CSV conversion of this
#      file (282,342 bytes, SHA-256 43f328fed84527159bbcf68d035d390f0964a319816dbcfb550709cf263c1ef2, in
#      makeLogjam/rawdata/); the county base built from the .txt is `isequal` to the one built from the .csv, column
#      by column and type for type (v0.3.2 C0, pre-flight P4), so the Census file is the input (MakePlan D6).
#   2. CenPop2020_Mean_CO.txt: U.S. Census Bureau, 2020 Centers of Population by County (each county's 2020
#      population and its mean center of population), comma-separated with a UTF-8 byte-order mark,
#        https://www2.census.gov/geo/docs/reference/cenpop2020/county/CenPop2020_Mean_CO.txt
#      171,276 bytes, SHA-256 4f754a3bda9714e5820d73bfac44ef1dab2b8c371f6c136305474cda7a752014.
#   3. list1_2023.csv: U.S. Census Bureau, 2023 delineation files, list 1, core based statistical areas (CBSAs),
#      metropolitan divisions and combined statistical areas (CSAs), one row per county of a CBSA, published as
#        https://www2.census.gov/programs-surveys/metro-micro/geographies/reference-files/2023/delineation-files/list1_2023.xlsx
#      (the workbook as kept in makeLogjam/rawdata/: 143,798 bytes, SHA-256
#      952c4b1e78acbb54e6ec9412434b7602fedacbf021736351a63c181bdb753629) and saved as CSV: the row of column names
#      first, one row per county, the title and note rows of the sheet removed, Latin-1 text (2 CBSA titles and 1 CSA
#      title carry a byte that is not UTF-8), 248,701 bytes, SHA-256
#      c54113d11a3794040bf8418a22873c3a07372c41d4ed89dccd3a41ec661e345d. Reading the workbook itself would need a
#      package Logjam does not depend on, so the saved CSV is the pinned input, with how it was saved stated (MakePlan
#      D6; v0.3.1's standard for list2_2023.csv). This table uses only its "CBSA Code", "FIPS State Code" and "FIPS
#      County Code".
#
# THE STEPS, every step that made the table v0.3.1 ships (`git log data/uscounty.csv data/uscounty.jls`): the county
# cells of makeLogjam/notebooks/makeAggDemandData_good.ipynb (cells 13 to 19, section "County", with list 1 from the
# CBSA cells 87 to 89), then the change of `ST` to `Symbol` in the .jls (8b568cb, 2026-01-31), then v0.2.8's and
# v0.2.9's changes to this table:
#   1. the county base (cells 13 and 14; census_common.jl's `countybase`): the Gazetteer and the centers of population
#      joined on GEOID, which the centers' file gives as STATEFP * 1000 + COUNTYFP (an inner join), with the columns
#      `STFIP` (STATEFP), `COFIP` (COUNTYFP), `NAME` (COUNAME, the centers' file's name, without "County"), `ST` (USPS),
#      `LAT` (LATITUDE), `LON` (LONGITUDE), `POP` (POPULATION), `ALAND` (ALAND_SQMI) and `AWATER` (AWATER_SQMI); the
#      rows with `STFIP` above 56 (Puerto Rico) dropped. Every one of the 3,221 counties of each file joins (asserted);
#      3,143 counties of the states and DC remain;
#   2. list 1 (cells 87 to 89; census_common.jl's `list1table`): read as CSV.jl reads it, its columns renamed by
#      position to cell 88's names (the file's own names asserted to be the ones cell 87 shows), the rows with `STFIP`
#      above 56 dropped: 1,844 of its 1,915 rows remain. No county is named twice (asserted);
#   3. `CBSA`, the code of the statistical area that holds the county, by a left join on (`STFIP`, `COFIP`) to list 1's
#      `CBSA`, `STFIP` and `COFIP` (cell 15 takes the list-1 frame the CBSA cells leave in memory, `df4 = df1`; cell 16
#      is `leftjoin(df3, df4[!,[1,10,11]], on=[:STFIP, :COFIP])`), `missing` for a county no row of list 1 names: 1,835
#      counties have a CBSA and 1,308 do not. Among the 1,308 are Connecticut's 8 counties: the 2023 list 1 delineates
#      Connecticut by its 9 planning regions (county codes 110 to 190), which the 2020 files do not have, so those 9
#      rows of list 1 join no county. Cells 18 and 19 write this frame as the CSV and the .jls; the write step below
#      does the same;
#   4. `ST` a `Symbol` (in the .jls at 8b568cb, 2026-01-31, which v0.2.8 kept), and `LON` before `LAT` (v0.2.8,
#      tools/migrate_census_lonfirst_v0_2_8.jl, which wrote the CSV from that .jls);
#   5. `ISCUS`, whether the county's center of population lies in `CUS_LIMITS`, ((-125, -65), (24, 50)), bounds
#      included, appended as the last column (v0.2.9, tools/add_iscus_v0_2_9.jl; census_common.jl's `iscus`).
# OMITTED: cells 107 to 112 ("Add CSA/CBSA and ISCUS to County"). Cell 108 joins the county base to list 1's CBSA, CSA
# and central/outlying columns and cell 110 adds ISCUS to that frame, but cells 111 and 112 write `df6`, the CSA frame
# of cell 102, to uscounty.csv and uscounty.jls. Neither frame is the shipped table: it has cell 16's one list-1
# column, `CBSA`, not cell 108's three, and its rows are counties, not CSAs.
#
# THE ROW ORDER: the counties with a CBSA first, then the counties without one, each group in the Gazetteer's order,
# which is ascending GEOID, that is by state and county code. It is the order the notebook's `leftjoin` gave (in
# DataFrames 1.x: the matched rows, then the unmatched, each in the left frame's order), as cell 16's output and the
# committed table show: the first rows are Alabama's counties 1, 3, 5, 7, 9 and 15, while 11 and 13, which have no
# CBSA, come after every county that has one. The script makes the order explicit, as make_usplace.jl does for places:
# the county base is built and asserted in ascending GEOID order, the join keeps the left frame's order
# (`order = :left`) and marks each row's match (`source`), the matched rows are taken first and then the rest, and the
# script asserts the rule: no county without a CBSA before one with, and each group in ascending GEOID order.
#
# OUTPUT, to the repository's data/ (or to <output directory>, for a trial run; every v0.3.2 run is to a scratch
# directory):
#   - uscounty.csv, written by CSV.jl's writer: LF line endings, each float in the shortest form that reads back as
#     itself, a missing `CBSA` empty, no time stamp, so every run gives the same bytes;
#   - uscounty.jls: the CSV read back with the column types below (`NAME` as `String31`, `ST` read as text and made a
#     `Symbol`, `CBSA` as a `Vector` with `missing`), serialized; the script asserts that it is the table it built,
#     value for value and column type for column type. Logjam reads the .jls.
# Prints each input's and each output's SHA-256 and size, the counts of the steps, and the run's time.
#
# Run at v0.3.2 (PCV C1, 2026-11-28; Julia 1.12.6, DataFrames 1.8.1, CSV 0.10.15), alone, to a scratch directory:
#   3,221 counties joined, 78 of Puerto Rico dropped, 3,143 kept; list 1's 1,915 rows, 71 of Puerto Rico dropped,
#   1,844 kept; 1,835 counties with a CBSA, then 1,308 without;
#   uscounty.csv SHA-256 621aa975513ddca0e531e4ac2a6642adcfdd75febf12804b1f37ed7747b2e024 (3,143 rows, 212,629
#     bytes), byte for byte v0.3.1's data/uscounty.csv as git stores it (LF line endings; MakePlan D2);
#   uscounty.jls SHA-256 4d94f992b7b843133e4a360536ee9686cdee5f83a5740bc2c3db05ae7dba6284 (304,032 bytes), `isequal`
#     to v0.3.1's column by column, with the same element types (a .jls is not a byte-identity target);
#   9.3 s from the script's start, 9.6 s wall with Julia's start-up (makeLogjam/plans/v0_3_2/measurements/c1/).
#   On Julia 1.13.4 (DataFrames 1.8.1, CSV 0.10.15) the same two files, byte for byte: the table has no sums.

const T0 = time()
include(joinpath(@__DIR__, "census_common.jl"))

const REPO = abspath(joinpath(@__DIR__, "..", ".."))
const DATA = joinpath(REPO, "data")

# the columns of the table and their element types, as v0.3.1's .jls has them
# (makeLogjam/plans/v0_3_2/measurements/jls-types.tsv)
const COLUMNS = ["STFIP" => Int64, "COFIP" => Int64, "NAME" => CSV.String31, "ST" => Symbol, "LON" => Float64,
                 "LAT" => Float64, "POP" => Int64, "ALAND" => Float64, "AWATER" => Float64,
                 "CBSA" => Union{Missing, Int64}, "ISCUS" => Bool]

function build(dir)
    p = countyinputs(dir)

    # 1. the county base (cells 13 and 14) and list 1 (cells 87 to 89)
    base = countybase(p.gaz, p.cenpop)
    l1 = list1table(p.list1)

    # 2. each county's CBSA from list 1 (cells 15 and 16), in the order the notebook's leftjoin gave
    df = leftjoin(base, l1[!, [:CBSA, :STFIP, :COFIP]], on = [:STFIP, :COFIP], order = :left, source = :_JOIN)
    nrow(df) == nrow(base) || error("a county matches two rows of list 1")
    df = df[[findall(==("both"), df._JOIN); findall(==("left_only"), df._JOIN)], :]
    select!(df, Not(:_JOIN))

    # the row order: the counties with a CBSA first, then the rest, each group in the Gazetteer's order
    n = count(!ismissing, df.CBSA)
    (all(!ismissing, df.CBSA[1:n]) && all(ismissing, df.CBSA[n+1:end])) ||
        error("the counties with a CBSA do not all come first")
    g = df.STFIP .* 1000 .+ df.COFIP
    (strictly_ascending(g[1:n]) && strictly_ascending(g[n+1:end])) ||
        error("a group of counties is not in the Gazetteer's order")
    println("CBSA: ", n, " counties with a CBSA first, then ", nrow(df) - n, " without, each in the Gazetteer's order")

    # 3. v0.2.8: ST a Symbol, LON before LAT; 4. v0.2.9: ISCUS, the last column
    df.ST = Symbol.(df.ST)
    df.ISCUS = iscus(df.LON, df.LAT)
    select!(df, first.(COLUMNS))
    checkschema(df, COLUMNS, "the table")
    return df
end

function main(dir, out = DATA)
    runinfo()
    isdir(dir) || error("no directory $dir")
    isdir(out) || mkpath(out)
    df = build(dir)
    writetable(df, COLUMNS, out, "uscounty")
    println("time: ", round(time() - T0; digits = 1), " s")
    return nothing
end

length(ARGS) in (1, 2) || error("usage: make_uscounty.jl <raw-data directory> [<output directory>]")
main(ARGS...)
