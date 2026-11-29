# make_uscsa.jl -- Logjam's CSA table, `uscsa()` (data/uscsa.csv and data/uscsa.jls), made from the U.S. Census
# Bureau's files: Logjam's processing of the combined statistical areas (CSAs), so that a new Census release goes
# through the same steps (Logjam v0.3.2, PCV C1; MakePlan D2, D6 and D7, on the pattern of make_usplace.jl). The table
# is built from the CBSA frame, itself built from the county base, in memory, so the script runs alone.
#
#   julia +1.12.6 --project=<repo> tools/data/make_uscsa.jl <raw-data directory> [<output directory>]
#
# INPUT, the one argument required: a directory holding the three files below (none is committed; Logjam's copies are
# in makeLogjam/rawdata/). They are also the inputs of make_uscounty.jl and make_uscbsa.jl, so their names, sizes and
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
#      D6; v0.3.1's standard for list2_2023.csv). One CSA title carries a Latin-1 byte that is not UTF-8; CSV.jl reads
#      and writes a text field's bytes as they are, so `NAME` carries it unchanged (v0.3.2 C0, pre-flight P1).
#
# THE STEPS, every step that made the table v0.3.1 ships (`git log data/uscsa.csv data/uscsa.jls`): the CSA cells of
# makeLogjam/notebooks/makeAggDemandData_good.ipynb (cells 100 to 106, section "CSA", on the CBSA frame of cells 87 to
# 95 and the county base of cells 13 and 14), then v0.2.8's and v0.2.9's changes to this table:
#   1. the county base (cells 13 and 14; census_common.jl's `countybase`; make_uscounty.jl's step 1) and list 1 (cells
#      87 to 89; census_common.jl's `list1table`): 3,143 counties and 1,844 rows of list 1;
#   2. the CBSA frame as cell 100 reads it (cells 91 to 95; census_common.jl's `cbsaframe`; make_uscbsa.jl's steps 3
#      to 6, before v0.2.8's change): 918 CBSAs with their centers, sums, kinds, CSAs and ISCUS, and the join of list 1
#      to the county base they were made from;
#   3. the CBSAs with a CSA (565 of the 918) joined on `CSA` to the (`CSA`, `CSA_TITLE`) pairs of the joined counties
#      with a CSA (cell 100, which selects the join's columns 3 and 7), an inner join, then `unique`. Each CSA has one
#      title (asserted), so `unique` leaves one row per CBSA (asserted);
#   4. the CBSAs grouped by `CSA` (cell 101) and combined (cell 102): `NAME` the CSA title (`unique`), the center of
#      the CBSAs' centers weighted by their populations (`LAT` by `centlat` and `LON` by `centlon`, the formulas of
#      make_uscbsa.jl's step 4, with Base's `sum`), and `POP`, `ALAND` and `AWATER` the CBSAs' sums: 180 CSAs;
#   5. the CSAs of population 0 dropped (cell 102, `filter!(r -> r.POP > 0, df6)`): none in the 2020 files. Cells 105
#      and 106 write this frame as the CSV and the .jls; the write step below does the same;
#   6. `NAME` a `String`, from the CSA title's column, which allows `missing` (no CSA lacks a title, asserted), and
#      `LON` before `LAT` (v0.2.8, tools/migrate_census_lonfirst_v0_2_8.jl);
#   7. `ISCUS`, whether the CSA's center lies in `CUS_LIMITS`, ((-125, -65), (24, 50)), bounds included, appended as
#      the last column (v0.2.9, tools/add_iscus_v0_2_9.jl; census_common.jl's `iscus`).
#
# THE ROW ORDER: ascending CSA code; within a CSA, its CBSAs in the CBSA frame's order, which is the order of the sums.
# It is the order the notebook gave: cell 101's output shows the groups in ascending order (the first CSA 101, the last
# 566), as the committed table has them, and the committed values are those of each CSA's CBSAs summed in the CBSA
# frame's order. The script makes it explicit: the join keeps the CBSA frame's order (`order = :left`), and the script
# asserts that after `unique` its rows are the CBSAs with a CSA, one each, in that order; the groups are taken in
# ascending order (`groupby(...; sort = true)`), which the script asserts. (Cell 100's output lists the joined rows in
# another order, Montgomery, Selma, Daphne-Fairhope-Foley, Mobile and on, but with each CSA's CBSAs in the CBSA frame's
# order, as here; the bytes of the result confirm the order of the sums.)
#
# OUTPUT, to the repository's data/ (or to <output directory>, for a trial run; every v0.3.2 run is to a scratch
# directory):
#   - uscsa.csv, written by CSV.jl's writer: LF line endings, each float in the shortest form that reads back as
#     itself, no time stamp, so every run gives the same bytes;
#   - uscsa.jls: the CSV read back with the column types below (`NAME` as `String`), serialized; the script asserts
#     that it is the table it built, value for value and column type for column type. Logjam reads the .jls.
# Prints each input's and each output's SHA-256 and size, the counts of the steps, and the run's time.
#
# Run at v0.3.2 (PCV C1, 2026-11-28; Julia 1.12.6, DataFrames 1.8.1, CSV 0.10.15), alone, to a scratch directory:
#   3,143 counties in the base; 918 CBSAs, 565 of them with a CSA; 180 CSAs, none of population 0;
#   uscsa.csv SHA-256 140513b31cbbf30a323639483019397940aeb77990695f9251b15d471768af76 (180 rows, 19,755 bytes), byte
#     for byte v0.3.1's data/uscsa.csv as git stores it (LF line endings; MakePlan D2);
#   uscsa.jls SHA-256 3ada315474d629eb36955a0360f79853ce4a6d338ccae8c20bd81b7ef672ac70 (14,679 bytes), `isequal` to
#     v0.3.1's column by column, with the same element types (a .jls is not a byte-identity target);
#   12.0 s from the script's start, 12.3 s wall with Julia's start-up (makeLogjam/plans/v0_3_2/measurements/c1/).
# On Julia 1.13.4 (DataFrames 1.8.1, CSV 0.10.15) the CSV differs from D2's in 1 of the 180 rows, in the last digit of
# the center's `LON` and in nothing else (his ruling on round `v032c0`, card `c0j113`: byte identity is held on Julia
# 1.12.6, and 1.13's difference is recorded here):
#     122 Atlanta--Athens-Clarke County--Sandy Springs, GA-AL  -84.31494821426968 on 1.13.4, -84.3149482142697 committed
#   (uscsa.csv 19,756 bytes, SHA-256 049e0124a96e5b72b1a4794686abc989dafc5aa74ad67d8d0f9a95755fc8e541; the .jls
#   differs in that one `LON` only). The cause: Julia 1.13's `sum` of 16 or more terms adds them in a different order
#   (v0.3.2 C0, pre-flight P1), in the CBSA step this table is built on. The CSA 122's 10 CBSAs include 12060
#   Atlanta-Sandy Springs-Roswell, GA, of 29 counties, one of the three CBSAs whose `LON` differs on 1.13.4
#   (make_uscbsa.jl). No CSA has 16 or more CBSAs (the largest has 10), so the CSA step's own sums are the same on both
#   versions; the CSA 548 also takes in a CBSA that differs (47900) and gives the same digits on both.
#   (makeLogjam/plans/v0_3_2/measurements/c1/compare-uscsa-1.13.4.log and group-sizes-1.12.6.log)

const T0 = time()
include(joinpath(@__DIR__, "census_common.jl"))

const REPO = abspath(joinpath(@__DIR__, "..", ".."))
const DATA = joinpath(REPO, "data")

# the columns of the table and their element types, as v0.3.1's .jls has them
# (makeLogjam/plans/v0_3_2/measurements/jls-types.tsv)
const COLUMNS = ["CSA" => Int64, "NAME" => String, "LON" => Float64, "LAT" => Float64, "POP" => Int64,
                 "ALAND" => Float64, "AWATER" => Float64, "ISCUS" => Bool]

function build(dir)
    p = countyinputs(dir)

    # 1. the county base (cells 13 and 14) and list 1 (cells 87 to 89)
    base = countybase(p.gaz, p.cenpop)
    l1 = list1table(p.list1)

    # 2. the CBSA frame as cell 100 reads it (cells 91 to 95, before v0.2.8's changes), and the join it was made from
    cb, j = cbsaframe(base, l1)

    # 3. the CBSAs with a CSA joined to the (CSA, CSA title) pairs of the join's counties, then `unique` (cell 100,
    #    which selects the join's columns 3 and 7, CSA and CSA_TITLE), in the CBSA frame's order
    cbc = dropmissing(cb, :CSA)
    titles = dropmissing(j[!, [:CSA, :CSA_TITLE]], :CSA)
    nrow(unique(titles)) == length(unique(titles.CSA)) || error("a CSA has two titles in list 1")
    df5 = unique(innerjoin(cbc, titles, on = :CSA, order = :left))
    df5.CBSA == cbc.CBSA || error("the joined rows are not the CBSAs with a CSA, one each, in the CBSA frame's order")
    println("CSA join: ", nrow(df5), " CBSAs with a CSA (of ", nrow(cb), "), one row each, in the CBSA frame's order")

    # 4. grouped by CSA (cell 101), in ascending CSA order, each CSA's CBSAs in the CBSA frame's order, and combined
    #    (cell 102); the CSAs of population 0 dropped (cell 102)
    gdf = groupby(df5, :CSA; sort = true)
    df = combine(gdf, :CSA_TITLE => unique => :NAME, [:POP, :LAT] => centlat => :LAT,
                 [:POP, :LON, :LAT] => centlon => :LON, :POP => sum => :POP, :ALAND => sum => :ALAND,
                 :AWATER => sum => :AWATER)
    strictly_ascending(df.CSA) || error("the CSAs are not one row each in ascending order")
    ng = nrow(df)
    filter!(r -> r.POP > 0, df)
    println("CSA: ", ng, " CSAs, in ascending order; ", ng - nrow(df), " of population 0 dropped, ", nrow(df), " kept")

    # 5. v0.2.8: NAME a String, LON before LAT; 6. v0.2.9: ISCUS, the last column
    any(ismissing, df.NAME) && error("a CSA has no title")
    df.NAME = String.(df.NAME)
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
    writetable(df, COLUMNS, out, "uscsa")
    println("time: ", round(time() - T0; digits = 1), " s")
    return nothing
end

length(ARGS) in (1, 2) || error("usage: make_uscsa.jl <raw-data directory> [<output directory>]")
main(ARGS...)
