# make_uszcta5.jl -- Logjam's five-digit ZIP Code Tabulation Area (ZCTA) table, `uszcta5()` (data/uszcta5.csv and
# data/uszcta5.jls), made from the U.S. Census Bureau's files: Logjam's processing of the five-digit ZCTAs, so that a
# new Census release goes through the same steps (Logjam v0.3.2, PCV C3; MakePlan D2, D5 and D7, on the pattern of
# make_usplace.jl).
#
#   julia +1.12.6 --project=<repo> tools/data/make_uszcta5.jl <raw-data directory> [<output directory>]
#
# INPUT, the one argument required: a directory holding the three files below (none is committed; Logjam's copies are
# in makeLogjam/rawdata/). They are also the inputs of make_uszcta3.jl, so their names, sizes and SHA-256s are pinned
# once, in census_common.jl's `ZCTA_INPUTS`. Each file's size and SHA-256 are checked before any of them is read; a
# file that differs is a stop. A new release is read by putting its files' names, sizes and SHA-256s in `ZCTA_INPUTS`
# (and its counts in `EXPECT`). The URLs are where the Census publishes each file; the script makes no network call.
#   1. 2023_Gaz_zcta_national.txt: U.S. Census Bureau, 2023 Gazetteer Files, ZIP Code Tabulation Areas (the 2020 ZCTAs,
#      the 50 states, the District of Columbia, Puerto Rico and the island areas), tab-separated, the file in
#        https://www2.census.gov/geo/docs/maps-data/data/gazetteer/2023_Gazetteer/2023_Gaz_zcta_national.zip
#      6,792,182 bytes, SHA-256 dd7e3573594f3898e503482a7538f1b9682be31ad095abe9bdcb427453a036eb. Its last column's
#      name, INTPTLONG, is padded with spaces in the file, so the column is found by its stripped name.
#   2. DECENNIALDHC2020.P1_2024-08-10T102007.zip: U.S. Census Bureau, 2020 Census Demographic and Housing
#      Characteristics File (DHC), table P1 (Total Population), every ZCTA, as data.census.gov exports it (a zip of the
#      table, its column metadata and its notes),
#        https://data.census.gov/table/DECENNIALDHC2020.P1?g=010XX00US$8600000
#      251,547 bytes, SHA-256 0fd21625d60ad855137bb5120b1bd04241214941fb47c605a705fb50f4267071. Only its member
#      DECENNIALDHC2020.P1-Data.csv is read (a second header row of labels, then one row per ZCTA; only NAME, "ZCTA5"
#      and the five digits, and P1_001N, the total population, are used). The script extracts it, by name, to a
#      temporary directory with p7zip_jll's 7-Zip (census_common.jl's `extracted`) and checks it against its own pin:
#      1,314,257 bytes, SHA-256 ba9cb9c5e2c6ac2812634ac08e5d82f45af686ce3c0c60643755496c5e16dc85. It begins with a
#      UTF-8 byte-order mark, which CSV.jl reads past. (The copy the notebook read, makeLogjam/old/DECENNIALDHC2020.P1-
#      Data.csv, 1,314,254 bytes, SHA-256 8e199ae5c22c1c3084e83bb08ad3319181032f763776541526b865cb58a5b4cf, is the
#      same file without the mark and gives the same table, v0.3.2 C0, pre-flight P3; the zip is the Census export, so
#      it is the input, MakePlan D5. The loose DECENNIALDHC2020.P1-Data.csv in makeLogjam/rawdata/ holds places, not
#      ZCTAs, and is not read.)
#   3. tab20_zcta520_county20_natl.txt: U.S. Census Bureau, 2020 ZCTA to County Relationship File, national (vintage
#      2020: the 2020 ZCTA5s to the 2020 counties), "|"-separated with a UTF-8 byte-order mark,
#        https://www2.census.gov/geo/docs/maps-data/data/rel2020/zcta520/tab20_zcta520_county20_natl.txt
#      6,821,287 bytes, SHA-256 3ed41278d637dc249e0323306f68be8a6c234e3090f4de88ef328dee71aeaaaf (v0.3.1's pin,
#      tools/v0_3_1/make_zcta_stfip.jl). Only GEOID_ZCTA5_20, GEOID_COUNTY_20, AREALAND_PART and AREAWATER_PART are
#      read.
#
# THE STEPS, every step that made the table v0.3.1 ships (`git log data/uszcta5.csv data/uszcta5.jls`): the ZCTA5
# cells of makeLogjam/notebooks/makeAggDemandData_good.ipynb (cells 60 to 70, section "ZCTA5"; census_common.jl's
# `zcta5frame`), then v0.2.8's change to this table, then v0.3.1's STFIP:
#   1. the territory ZIP ranges as cell 60 states them (census_common.jl's `ZIP_TERRITORIES`): Guam, American Samoa,
#      Palau, the Federated States of Micronesia, the Northern Mariana Islands, Puerto Rico's 00600 to 00799 and the
#      U.S. Virgin Islands; Hawaii's range is commented out, so Hawaii is kept, and Puerto Rico's range ends at 00799,
#      so the 40 Puerto Rico ZCTAs of 009xx are kept. A ZCTA is in a range with its bounds included (cell 61);
#   2. the Gazetteer (cell 62): `LON` its INTPTLONG column, the ZCTAs in the ranges dropped;
#   3. the population (cell 63): the row of labels removed, `GEOID` the ZCTA's five digits and `POP` the total, both
#      parsed as Int64, the ZCTAs in the ranges dropped;
#   4. the two joined on GEOID (cell 66, an inner join), every ZCTA of each file kept (cells 64 and 67, asserted), with
#      the columns `ZCTA5` (GEOID), `LAT` (INTPTLAT), `LON`, `POP`, `ALAND` (ALAND_SQMI) and `AWATER` (AWATER_SQMI);
#   5. `ISCUS`, whether the ZCTA's point lies in `CUS_LIMITS`, ((-125, -65), (24, 50)), bounds included (cell 68;
#      census_common.jl's `iscus`). Cells 70 and 71 write this frame as the CSV and the .jls;
#   6. `LON` before `LAT` (v0.2.8, tools/migrate_census_lonfirst_v0_2_8.jl);
#   7. `STFIP`, the ZCTA's state, appended as the last column (v0.3.1, tools/v0_3_1/make_zcta_stfip.jl, MakePlan D4 of
#      v0.3.1; census_common.jl's `read_parts`, `pick` and `zcta5_stfip`, moved there from that script): the state
#      holding the most of the ZCTA's land, its county parts in the relationship file summed by state; with no land,
#      the most water; a tie to the smaller state FIPS code. Every ZCTA must be in the file.
# The script asserts the counts: 33,682 ZCTAs, the 40 Puerto Rico ZCTAs (009xx) present with STFIP 72, and no ZCTA in
# the dropped ranges.
#
# THE ROW ORDER: ascending ZCTA5. It is the order of both files, each of which the script asserts is in ascending ZCTA
# order without a repeat; the join is made in the population table's order (`order = :left`, the notebook's left side)
# and the script asserts the result ascends.
#
# OUTPUT, to the repository's data/ (or to <output directory>, for a trial run; every v0.3.2 run is to a scratch
# directory):
#   - uszcta5.csv, written by CSV.jl's writer: LF line endings, each float in the shortest form that reads back as
#     itself, no time stamp, so every run gives the same bytes;
#   - uszcta5.jls: the CSV read back with the column types below, serialized; the script asserts that it is the table
#     it built, value for value and column type for column type. Logjam reads the .jls.
# Prints each input's and each output's SHA-256 and size, the counts of the steps, the STFIP rule's counts, and the
# run's time.
#
# Run at v0.3.2 (PCV C3, 2026-11-28; Julia 1.12.6, DataFrames 1.8.1, CSV 0.10.15), alone, to a scratch directory:
#   33,791 ZCTAs in the Gazetteer (109 in the territory ranges dropped) and 33,774 in the population table (92
#   dropped), 33,682 joined, every one of each file; STFIP: 137 ZCTAs cross a state line, none without land, no tie;
#   the 40 Puerto Rico ZCTAs STFIP 72;
#   uszcta5.csv SHA-256 fee98453f863f4ac6e93eaf7cbabf8a6ad5431d72ff139af32f616ba173e1adc (33,682 rows, 1,756,817
#     bytes), byte for byte v0.3.1's data/uszcta5.csv as git stores it (LF line endings; MakePlan D2);
#   uszcta5.jls SHA-256 64cc243eb7dfa6b2b56ea642eefcf211bb6cadad4e85477dd9772b6f93afbbaa (1,886,783 bytes), `isequal`
#     to v0.3.1's column by column, with the same element types (a .jls is not a byte-identity target);
#   STFIP: census_common.jl's rule gives v0.3.1's committed STFIP on every one of the 33,682 rows;
#   7.6 s from the script's start, 7.9 s wall with Julia's start-up (makeLogjam/plans/v0_3_2/measurements/c3/).
# On Julia 1.13.4 (DataFrames 1.8.1, CSV 0.10.15) the same two files, byte for byte: no step of this table sums.

const T0 = time()
include(joinpath(@__DIR__, "census_common.jl"))

const REPO = abspath(joinpath(@__DIR__, "..", ".."))
const DATA = joinpath(REPO, "data")

# the 2020 files' counts the script asserts (a new release's are its own, set with ZCTA_INPUTS)
const EXPECT = (rows = 33_682, pr = 40)

# the columns of the table and their element types, as v0.3.1's .jls has them
# (makeLogjam/plans/v0_3_2/measurements/jls-types.tsv)
const COLUMNS = ["ZCTA5" => Int64, "LON" => Float64, "LAT" => Float64, "POP" => Int64, "ALAND" => Float64,
                 "AWATER" => Float64, "ISCUS" => Bool, "STFIP" => Int64]

function build(dir)
    mktempdir() do tmp
        p = zctainputs(dir, tmp)

        # 1 to 5. the five-digit ZCTA frame (cells 60 to 68)
        df = zcta5frame(p.gaz, p.dhc)
        nrow(df) == EXPECT.rows || error("$(nrow(df)) ZCTAs, not $(EXPECT.rows)")
        any(z -> in_any_range(z, ZIP_TERRITORIES), df.ZCTA5) && error("a ZCTA in the dropped ranges is kept")

        # 7. v0.3.1: STFIP, by the rule, from the relationship file
        df.STFIP = zcta5_stfip(read_parts(p.rel), df.ZCTA5)
        pr = findall(z -> 900 <= z <= 999, df.ZCTA5)
        (length(pr) == EXPECT.pr && all(==(72), df.STFIP[pr])) ||
            error("the Puerto Rico ZCTAs (009xx) are $(length(pr)), not $(EXPECT.pr), or not all STFIP 72")
        println("Puerto Rico (009xx): ", length(pr), " ZCTAs, every one STFIP 72; no ZCTA in the dropped ranges")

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
    writetable(df, COLUMNS, out, "uszcta5")
    println("time: ", round(time() - T0; digits = 1), " s")
    return nothing
end

length(ARGS) in (1, 2) || error("usage: make_uszcta5.jl <raw-data directory> [<output directory>]")
main(ARGS...)
