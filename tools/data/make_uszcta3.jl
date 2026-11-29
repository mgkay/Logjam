# make_uszcta3.jl -- Logjam's three-digit ZIP Code Tabulation Area (ZCTA) table, `uszcta3()` (data/uszcta3.csv and
# data/uszcta3.jls), made from the U.S. Census Bureau's files: Logjam's processing of the three-digit ZCTAs, so that a
# new Census release goes through the same steps (Logjam v0.3.2, PCV C3; MakePlan D2, D3, D5 and D7, on the pattern of
# make_usplace.jl). The table is built from the five-digit ZCTA frame, in memory, so the script runs alone.
#
#   julia +1.12.6 --project=<repo> tools/data/make_uszcta3.jl <raw-data directory> [<output directory>]
#
# INPUT, the one argument required: a directory holding the three files below (none is committed; Logjam's copies are
# in makeLogjam/rawdata/). They are also the inputs of make_uszcta5.jl, so their names, sizes and SHA-256s are pinned
# once, in census_common.jl's `ZCTA_INPUTS`. Each file's size and SHA-256 are checked before any of them is read; a
# file that differs is a stop. A new release is read by putting its files' names, sizes and SHA-256s in `ZCTA_INPUTS`
# (and its counts in `EXPECT`). The URLs are where the Census publishes each file; the script makes no network call.
# make_uszcta5.jl's header describes each file in full.
#   1. 2023_Gaz_zcta_national.txt: U.S. Census Bureau, 2023 Gazetteer Files, ZIP Code Tabulation Areas, tab-separated,
#      the file in
#        https://www2.census.gov/geo/docs/maps-data/data/gazetteer/2023_Gazetteer/2023_Gaz_zcta_national.zip
#      6,792,182 bytes, SHA-256 dd7e3573594f3898e503482a7538f1b9682be31ad095abe9bdcb427453a036eb.
#   2. DECENNIALDHC2020.P1_2024-08-10T102007.zip: U.S. Census Bureau, 2020 Census Demographic and Housing
#      Characteristics File (DHC), table P1 (Total Population), every ZCTA, as data.census.gov exports it,
#        https://data.census.gov/table/DECENNIALDHC2020.P1?g=010XX00US$8600000
#      251,547 bytes, SHA-256 0fd21625d60ad855137bb5120b1bd04241214941fb47c605a705fb50f4267071; its member
#      DECENNIALDHC2020.P1-Data.csv, extracted to a temporary directory with p7zip_jll's 7-Zip and checked, 1,314,257
#      bytes, SHA-256 ba9cb9c5e2c6ac2812634ac08e5d82f45af686ce3c0c60643755496c5e16dc85, is the one read.
#   3. tab20_zcta520_county20_natl.txt: U.S. Census Bureau, 2020 ZCTA to County Relationship File, national,
#        https://www2.census.gov/geo/docs/maps-data/data/rel2020/zcta520/tab20_zcta520_county20_natl.txt
#      6,821,287 bytes, SHA-256 3ed41278d637dc249e0323306f68be8a6c234e3090f4de88ef328dee71aeaaaf (v0.3.1's pin).
#
# THE STEPS, every step that made the table v0.3.1 ships (`git log data/uszcta3.csv data/uszcta3.jls`): the ZCTA3
# cells of makeLogjam/notebooks/makeAggDemandData_good.ipynb (cells 73 to 76 and 78 to 80, section "ZCTA3", on the
# five-digit frame of cells 60 to 68), without cell 77, then v0.2.8's change to this table, then v0.3.1's STFIP:
#   1. the five-digit ZCTA frame (cells 60 to 68; census_common.jl's `zcta5frame`; make_uszcta5.jl's steps 1 to 5):
#      33,682 ZCTAs in ascending order, with their points, populations, areas and ISCUS;
#   2. `ZCTA3`, the first three digits, `floor.(Int64, ZCTA5 / 100)` as cell 74 writes it (asserted equal to the
#      integer quotient);
#   3. the ZCTAs grouped by `ZCTA3` (cell 75): 892 groups;
#   4. combined (cell 76): `LAT` and `LON` the population-weighted center of the members' points (`centlat` and
#      `centlon`, census_common.jl's, the notebook's two formulas with Base's `sum`; MakePlan D7), `POP`, `ALAND` and
#      `AWATER` the members' sums, and `ISCUS` the `all` of the members' ISCUS;
#   5. the groups of population 0 dropped (cell 76, `filter!(r -> r.POP > 0, df2)`; their centers are 0/0): 202 and
#      753, both continental, 890 kept. Cells 79 and 80 write this frame as the CSV and the .jls;
#   OMITTED: cell 77, `dfCUS = filter!(r -> r.ISCUS == true, df2)`, the in-place filter that kept only the groups with
#      ISCUS true (884 rows in the notebook's output, without Puerto Rico's 9, Hawaii's 967 and 968 and Alaska's 995 to
#      999). The fix of 2026-01-31 (7c0265c, "Fix uszcta3 to include Alaska and Hawaii", and e38d979, the CSV) restored
#      those 8 groups, with ISCUS the `all` of the members' (false for each of the 8), so the table v0.3.1 ships is the
#      frame of step 5 without that filter (D3b, his accept on card `d3zcta3`). The fix's message gives "892 rows",
#      the count of groups before step 5's population filter; the file it wrote has 890;
#   6. `LON` before `LAT` (v0.2.8, tools/migrate_census_lonfirst_v0_2_8.jl);
#   7. `STFIP`, the three-digit ZCTA's state, appended as the last column (v0.3.1, tools/v0_3_1/make_zcta_stfip.jl,
#      MakePlan D4 of v0.3.1; census_common.jl's `read_parts`, `pick` and `zcta3_stfip`, moved there from that script):
#      the state holding the most land summed over its five-digit members, each member's county parts in the
#      relationship file counted in the state that holds them; with no land, the most water; a tie to the smaller
#      state FIPS code. Every member must be in the file.
# The script asserts the counts: 890 groups, in ascending order; ISCUS false on exactly 9, 967, 968, 995, 996, 997,
# 998 and 999; the groups 202 and 753, of population 0, absent; ZCTA3 9 (Puerto Rico) STFIP 72.
#
# THE ROW ORDER: ascending ZCTA3; within a group, its ZCTAs in the five-digit frame's order, ascending ZCTA5, which is
# the order of the sums. It is the order the notebook gave: cell 75's output shows the groups in ascending order (the
# first 9, the last 999), as the committed table has them, and the committed values are those of each group's members
# summed in ascending order. The script makes it explicit: the groups are taken in ascending order (`groupby(...; sort =
# true)`, which keeps each group's rows in the frame's order), and the script asserts that the result ascends.
#
# OUTPUT, to the repository's data/ (or to <output directory>, for a trial run; every v0.3.2 run is to a scratch
# directory):
#   - uszcta3.csv, written by CSV.jl's writer: LF line endings, each float in the shortest form that reads back as
#     itself, no time stamp, so every run gives the same bytes;
#   - uszcta3.jls: the CSV read back with the column types below, serialized; the script asserts that it is the table
#     it built, value for value and column type for column type. Logjam reads the .jls.
# Prints each input's and each output's SHA-256 and size, the counts of the steps, the STFIP rule's counts, and the
# run's time.
#
# Run at v0.3.2 (PCV C3, 2026-11-28; Julia 1.12.6, DataFrames 1.8.1, CSV 0.10.15), alone, to a scratch directory:
#   33,682 ZCTAs in the five-digit frame; 892 groups, 2 of population 0 dropped (202, 753), 890 kept, ISCUS false on
#   the 8 above; STFIP: 91 groups with members in more than one state (and for ZCTA3 967 the relationship file also
#   has 96799, American Samoa, which is not a member and is not counted, as at v0.3.1);
#   uszcta3.csv SHA-256 7c60ed0ff6859b6b33c7e91a5c2e7f2688fb66c873a165450765f1897881dcac (890 rows, 74,864 bytes),
#     byte for byte v0.3.1's data/uszcta3.csv as git stores it (LF line endings; MakePlan D2);
#   uszcta3.jls SHA-256 2d994d3c111dd7847923fc919cbdb35c61ad5fdad797858582f4b8c4aef42ea7 (50,174 bytes), `isequal` to
#     v0.3.1's column by column, with the same element types (a .jls is not a byte-identity target);
#   STFIP: census_common.jl's rule gives v0.3.1's committed STFIP on every one of the 890 rows;
#   9.0 s from the script's start, 9.3 s wall with Julia's start-up (makeLogjam/plans/v0_3_2/measurements/c3/).
# On Julia 1.13.4 (DataFrames 1.8.1, CSV 0.10.15) the CSV differs from D2's in 385 of the 890 rows, in the last digits
# of the center's `LON` or `LAT` and in nothing else (his ruling on round `v032c0`, card `c0j113`: the centers use the
# notebook's `sum`, byte identity is held on Julia 1.12.6, and 1.13's difference is recorded here): `LON` in 310 rows,
# by 1 to 4 units in the last place, and `LAT` in 198, by 1 to 3, both in 123. For example:
#     12  LAT 42.456204312733064 on 1.13.4, 42.45620431273305 committed
#     18  LON -71.20405743472547 on 1.13.4, -71.20405743472546 committed
#   (uszcta3.csv 74,885 bytes, SHA-256 c264c2893cc8b852f8e24e024f05acb66bc8a65449289580c1d76ca892913859; the .jls
#   differs in those `LON` and `LAT` values only, and `ZCTA3`, `POP`, `ALAND`, `AWATER`, `ISCUS` and `STFIP` are the
#   same.) The cause: Julia 1.13's `sum` of 16 or more terms adds them in a different order (v0.3.2 C0, pre-flight P1),
#   and a center is a `sum` over the group's members. Every group that differs has 16 or more members (16 to 86); 346
#   of the 731 groups of 16 or more give the same digits on both versions. The members' sums of `POP`, `ALAND` and
#   `AWATER` in `combine` are the same on both, as P1 found for the CBSA areas.
#   (makeLogjam/plans/v0_3_2/measurements/c3/compare-uszcta3-1.13.4.log and ulp-uszcta3-1.13.4.log)

const T0 = time()
include(joinpath(@__DIR__, "census_common.jl"))

const REPO = abspath(joinpath(@__DIR__, "..", ".."))
const DATA = joinpath(REPO, "data")

# the 2020 files' counts the script asserts (a new release's are its own, set with ZCTA_INPUTS)
const EXPECT = (zcta5 = 33_682, groups = 892, rows = 890, zeropop = [202, 753],
                notcus = [9, 967, 968, 995, 996, 997, 998, 999])

# the columns of the table and their element types, as v0.3.1's .jls has them
# (makeLogjam/plans/v0_3_2/measurements/jls-types.tsv)
const COLUMNS = ["ZCTA3" => Int64, "LON" => Float64, "LAT" => Float64, "POP" => Int64, "ALAND" => Float64,
                 "AWATER" => Float64, "ISCUS" => Bool, "STFIP" => Int64]

function build(dir)
    mktempdir() do tmp
        p = zctainputs(dir, tmp)

        # 1. the five-digit ZCTA frame (cells 60 to 68)
        z5 = zcta5frame(p.gaz, p.dhc)
        nrow(z5) == EXPECT.zcta5 || error("$(nrow(z5)) ZCTAs, not $(EXPECT.zcta5)")

        # 2. ZCTA3 (cells 73 and 74)
        df1 = copy(z5)
        df1.ZCTA3 = floor.(Int64, df1[!, :ZCTA5] / 100)
        df1.ZCTA3 == df1.ZCTA5 .÷ 100 || error("floor(ZCTA5 / 100) is not the first three digits")

        # 3. grouped (cell 75), in ascending order, each group's ZCTAs in the frame's order
        gdf = groupby(df1, :ZCTA3; sort = true)
        length(gdf) == EXPECT.groups || error("$(length(gdf)) groups, not $(EXPECT.groups)")

        # 4. combined (cell 76)
        df = combine(gdf, [:POP, :LAT] => centlat => :LAT, [:POP, :LON, :LAT] => centlon => :LON,
                     :POP => sum => :POP, :ALAND => sum => :ALAND, :AWATER => sum => :AWATER,
                     :ISCUS => all => :ISCUS)
        strictly_ascending(df.ZCTA3) || error("the groups are not one row each in ascending order")

        # 5. the groups of population 0 dropped (cell 76); cell 77's in-place ISCUS filter omitted (D3b)
        zero = df.ZCTA3[df.POP .== 0]
        filter!(r -> r.POP > 0, df)
        zero == EXPECT.zeropop || error("the groups of population 0 are $zero, not $(EXPECT.zeropop)")
        nrow(df) == EXPECT.rows || error("$(nrow(df)) groups kept, not $(EXPECT.rows)")
        isempty(intersect(df.ZCTA3, EXPECT.zeropop)) || error("a group of population 0 is kept")
        nc = df.ZCTA3[.!df.ISCUS]
        nc == EXPECT.notcus || error("ISCUS is false on $nc, not on exactly $(EXPECT.notcus)")
        println("ZCTA3: ", length(gdf), " groups, in ascending order; ", length(zero), " of population 0 dropped (",
                join(zero, ", "), "), ", nrow(df), " kept; ISCUS false on ", join(nc, ", "),
                " (cell 77's filter omitted)")

        # 7. v0.3.1: STFIP, by the three-digit rule, from the relationship file
        df.STFIP = zcta3_stfip(read_parts(p.rel), z5.ZCTA5, df.ZCTA3)
        df.STFIP[df.ZCTA3 .== 9] == [72] || error("ZCTA3 9 (Puerto Rico) is not STFIP 72")

        # 6. v0.2.8: LON before LAT (the columns in the table's order, STFIP last)
        select!(df, first.(COLUMNS))
        checkschema(df, COLUMNS, "the table")
        return df
    end
end

function main(dir, out = DATA)
    runinfo()
    isdir(dir) || error("no directory $dir")
    isdir(out) || mkpath(out)
    df = build(dir)
    writetable(df, COLUMNS, out, "uszcta3")
    println("time: ", round(time() - T0; digits = 1), " s")
    return nothing
end

length(ARGS) in (1, 2) || error("usage: make_uszcta3.jl <raw-data directory> [<output directory>]")
main(ARGS...)
