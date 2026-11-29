# make_uscbsa.jl -- Logjam's CBSA table, `uscbsa()` (data/uscbsa.csv and data/uscbsa.jls), made from the U.S. Census
# Bureau's files: Logjam's processing of the core based statistical areas (CBSAs), so that a new Census release goes
# through the same steps (Logjam v0.3.2, PCV C1; MakePlan D2, D6 and D7, on the pattern of make_usplace.jl). The
# table is built from the county base in memory, so the script runs alone.
#
#   julia +1.12.6 --project=<repo> tools/data/make_uscbsa.jl <raw-data directory> [<output directory>]
#
# INPUT, the one argument required: a directory holding the three files below (none is committed; Logjam's copies are
# in makeLogjam/rawdata/). They are also the inputs of make_uscounty.jl and make_uscsa.jl, so their names, sizes and
# SHA-256s are pinned once, in census_common.jl's `COUNTY_INPUTS`. Each file's size and SHA-256 are checked before any
# of them is read; a file that differs is a stop. A new release is read by putting its files' names, sizes and SHA-256s
# in `COUNTY_INPUTS`. The URLs are where the Census publishes each file; the script makes no network call.
#   1. 2020_Gaz_counties_national.txt: U.S. Census Bureau, 2020 Gazetteer Files, Counties, tab-separated, the file in
#        https://www2.census.gov/geo/docs/maps-data/data/gazetteer/2020_Gazetteer/2020_Gaz_counties_national.zip
#      647,629 bytes, SHA-256 0f309672a9aa8b1bd34cbcb62d84e7e1bdbb91ceb977f1cbc9d25ab85668c13f. The notebook read a
#      CSV conversion of it (2020_Gaz_counties_national.csv, 282,342 bytes, SHA-256
#      43f328fed84527159bbcf68d035d390f0964a319816dbcfb550709cf263c1ef2); the county base from the .txt is `isequal`
#      to the one from the .csv (v0.3.2 C0, pre-flight P4), so the Census file is the input (MakePlan D6).
#   2. CenPop2020_Mean_CO.txt: U.S. Census Bureau, 2020 Centers of Population by County, comma-separated with a UTF-8
#      byte-order mark,
#        https://www2.census.gov/geo/docs/reference/cenpop2020/county/CenPop2020_Mean_CO.txt
#      171,276 bytes, SHA-256 4f754a3bda9714e5820d73bfac44ef1dab2b8c371f6c136305474cda7a752014.
#   3. list1_2023.csv: U.S. Census Bureau, 2023 delineation files, list 1, core based statistical areas (CBSAs),
#      metropolitan divisions and combined statistical areas (CSAs), one row per county of a CBSA, published as
#        https://www2.census.gov/programs-surveys/metro-micro/geographies/reference-files/2023/delineation-files/list1_2023.xlsx
#      (the workbook as kept in makeLogjam/rawdata/: 143,798 bytes, SHA-256
#      952c4b1e78acbb54e6ec9412434b7602fedacbf021736351a63c181bdb753629) and saved as CSV: the row of column names
#      first, one row per county, the title and note rows of the sheet removed, Latin-1 text, 248,701 bytes, SHA-256
#      c54113d11a3794040bf8418a22873c3a07372c41d4ed89dccd3a41ec661e345d. Reading the workbook itself would need a
#      package Logjam does not depend on, so the saved CSV is the pinned input, with how it was saved stated (MakePlan
#      D6; v0.3.1's standard for list2_2023.csv). Two CBSA titles carry a Latin-1 byte that is not UTF-8; CSV.jl reads
#      and writes a text field's bytes as they are, so `NAME` carries them unchanged (v0.3.2 C0, pre-flight P1).
#
# THE STEPS, every step that made the table v0.3.1 ships (`git log data/uscbsa.csv data/uscbsa.jls`): the CBSA cells
# of makeLogjam/notebooks/makeAggDemandData_good.ipynb (cells 87 to 98, section "CBSA", on the county base of cells 13
# and 14), then v0.2.8's change to this table:
#   1. the county base (cells 13 and 14; census_common.jl's `countybase`; make_uscounty.jl's step 1): 3,143 counties
#      of the states and DC, in the Gazetteer's order. Cell 91 joins list 1 to `df2`, which cell 90's output shows as
#      this base, 3,143 rows of its nine columns;
#   2. list 1 (cells 87 to 89; census_common.jl's `list1table`; make_uscounty.jl's step 2): 1,844 of its 1,915 rows,
#      the territories dropped;
#   3. list 1 joined to the county base on (`STFIP`, `COFIP`), an inner join (cell 91; census_common.jl's
#      `cbsaframe`, as are steps 4 to 6): 1,835 counties. The other 9 rows of list 1 are Connecticut's planning regions
#      (county codes 110 to 190), which the 2020 files do not have;
#   4. the counties grouped by `CBSA` (cell 92) and combined (cell 93): `NAME` the CBSA title (`unique`), the center
#      (`LAT` by `centlat`, `sum(w .* y) / sum(w)`, and `LON` by `centlon`,
#      `sum(w .* x .* cos.(y .* π / 180)) / sum(w .* cos.(y .* π / 180))`, with `w` the counties' populations, `x`
#      their longitudes and `y` their latitudes; the notebook's formulas, with Base's `sum`), `POP`, `ALAND` and
#      `AWATER` the counties' sums, `M_MSA` the kind of area (`unique`), and `CSA` the one CSA the counties name or
#      `missing` (`unique_or_missing`). Each CBSA has one title and one kind, so it has one row (asserted): 918 CBSAs;
#   5. the CBSAs of population 0 dropped (cell 93, `filter!(r -> r.POP > 0, df4)`): none in the 2020 files;
#   6. `ISCUS`, whether the CBSA's center lies in `CUS_LIMITS`, ((-125, -65), (24, 50)), bounds included (cells 94
#      and 95; census_common.jl's `iscus`). Cells 97 and 98 write this frame as the CSV and the .jls; the write step
#      below does the same;
#   7. `LON` before `LAT`, and `M_MSA` replaced in its place by `IS_MSA`, `M_MSA == "Metropolitan Statistical Area"`
#      (v0.2.8, tools/migrate_census_lonfirst_v0_2_8.jl): 382 metropolitan, 536 micropolitan. Every `M_MSA` is
#      "Metropolitan Statistical Area" or "Micropolitan Statistical Area" (asserted).
#
# THE ROW ORDER: each CBSA in the order it first appears among the joined counties, which are in the Gazetteer's order
# (ascending GEOID); within a CBSA, its counties in that order, which is the order of the sums. It is the order the
# notebook gave: cell 91's output lists the joined rows in the county frame's order (it begins with Montgomery, AL, the
# CBSA of Autauga, the first county), and the committed table lists the CBSAs in the order of their first appearance
# there. The script makes it explicit: the join keeps the county base's order (`order = :right`, asserted ascending
# GEOID), the groups are taken in order of first appearance (`groupby(...; sort = false)`), and the script asserts
# that the CBSAs are those of the joined counties in the order each first appears.
#
# OUTPUT, to the repository's data/ (or to <output directory>, for a trial run; every v0.3.2 run is to a scratch
# directory):
#   - uscbsa.csv, written by CSV.jl's writer: LF line endings, each float in the shortest form that reads back as
#     itself, a missing `CSA` empty, no time stamp, so every run gives the same bytes;
#   - uscbsa.jls: the CSV read back with the column types below (`NAME` as `String`, `CSA` as a `Vector` with
#     `missing`), serialized; the script asserts that it is the table it built, value for value and column type for
#     column type. Logjam reads the .jls. (`IS_MSA` is a `Vector{Bool}`, as CSV.jl reads it back; in the committed
#     .jls it is a `BitVector`, from v0.2.8's `.==`. The element type is `Bool` in both and the values are `isequal`;
#     MakePlan D2 compares values and element types, not the container.)
# Prints each input's and each output's SHA-256 and size, the counts of the steps, and the run's time.
#
# Run at v0.3.2 (PCV C1, 2026-11-28; Julia 1.12.6, DataFrames 1.8.1, CSV 0.10.15), alone, to a scratch directory:
#   3,143 counties in the base; 1,844 rows of list 1, 1,835 joined (9 of Connecticut join none); 918 CBSAs, none of
#   population 0; 382 metropolitan;
#   uscbsa.csv SHA-256 058ace1194f728f1e26729ea76ec8ae43cd2207c165d1de5dd831939d426b86b (918 rows, 83,615 bytes),
#     byte for byte v0.3.1's data/uscbsa.csv as git stores it (LF line endings; MakePlan D2);
#   uscbsa.jls SHA-256 c799b6499432e7f8ef70cb6915ae950d7eceda289670172d3e3939a3cd40d8c9 (66,027 bytes), `isequal` to
#     v0.3.1's column by column, with the same element types (a .jls is not a byte-identity target);
#   10.3 s from the script's start, 10.5 s wall with Julia's start-up (makeLogjam/plans/v0_3_2/measurements/c1/).
# On Julia 1.13.4 (DataFrames 1.8.1, CSV 0.10.15) the CSV differs from D2's in 3 of the 918 rows, in the last digit
# of the center's `LON` and in nothing else (his ruling on round `v032c0`, card `c0j113`: byte identity is held on
# Julia 1.12.6, and 1.13's difference is recorded here):
#     47900 Washington-Arlington-Alexandria, DC-VA-MD-WV  -77.2100086408672 on 1.13.4, -77.21000864086722 committed
#     12060 Atlanta-Sandy Springs-Roswell, GA             -84.33944792006082 on 1.13.4, -84.33944792006086 committed
#     40060 Richmond, VA                                  -77.48826272950603 on 1.13.4, -77.48826272950602 committed
#   (uscbsa.csv 83,614 bytes, SHA-256 cc47c17cd9bbe4424cbddd06b01f4a2487e9eac993908964559a7ea497e9b031; the .jls
#   differs in those three `LON` values only). The cause: Julia 1.13's `sum` of 16 or more terms adds them in a
#   different order (v0.3.2 C0, pre-flight P1: the cosines and products agree bit for bit on both versions, and a
#   strict left-to-right sum agrees too). The three are among the five CBSAs of 16 or more counties (of 23, 29 and 17
#   counties, in the order listed; the other two, 35620 New York-Newark-Jersey City, NY-NJ, of 22, and 47260 Virginia Beach-Chesapeake-
#   Norfolk, VA-NC, of 18, give the same digits on both); every other CBSA is summed over fewer than 16 counties.
#   (makeLogjam/plans/v0_3_2/measurements/c1/compare-uscbsa-1.13.4.log and group-sizes-1.12.6.log)

const T0 = time()
include(joinpath(@__DIR__, "census_common.jl"))

const REPO = abspath(joinpath(@__DIR__, "..", ".."))
const DATA = joinpath(REPO, "data")

# list 1's two kinds of area; IS_MSA is true for the first
const METRO, MICRO = "Metropolitan Statistical Area", "Micropolitan Statistical Area"

# the columns of the table and their element types, as v0.3.1's .jls has them
# (makeLogjam/plans/v0_3_2/measurements/jls-types.tsv)
const COLUMNS = ["CBSA" => Int64, "NAME" => String, "LON" => Float64, "LAT" => Float64, "POP" => Int64,
                 "ALAND" => Float64, "AWATER" => Float64, "IS_MSA" => Bool, "CSA" => Union{Missing, Int64},
                 "ISCUS" => Bool]

function build(dir)
    p = countyinputs(dir)

    # 1. the county base (cells 13 and 14) and list 1 (cells 87 to 89)
    base = countybase(p.gaz, p.cenpop)
    l1 = list1table(p.list1)

    # 2. the CBSA frame (cells 91 to 95), in the order each CBSA first appears among the joined counties
    df, _ = cbsaframe(base, l1)

    # 3. v0.2.8: M_MSA replaced in place by IS_MSA, LON before LAT
    all(m -> m == METRO || m == MICRO, df.M_MSA) || error("a CBSA's kind is neither \"$METRO\" nor \"$MICRO\"")
    df.IS_MSA = map(==(METRO), df.M_MSA)
    println("IS_MSA: ", count(df.IS_MSA), " metropolitan, ", count(!, df.IS_MSA), " micropolitan")
    select!(df, first.(COLUMNS))
    checkschema(df, COLUMNS, "the table")
    return df
end

function main(dir, out = DATA)
    runinfo()
    isdir(dir) || error("no directory $dir")
    isdir(out) || mkpath(out)
    df = build(dir)
    writetable(df, COLUMNS, out, "uscbsa")
    println("time: ", round(time() - T0; digits = 1), " s")
    return nothing
end

length(ARGS) in (1, 2) || error("usage: make_uscbsa.jl <raw-data directory> [<output directory>]")
main(ARGS...)
