# census_common.jl -- the steps Logjam's Census table scripts share, included by each `tools/data/make_<table>.jl`
# (Logjam v0.3.2, PCV C2; MakePlan D7). Base Julia plus CSV, DataFrames, Serialization, SHA and p7zip_jll; SHA and
# p7zip_jll are Julia standard libraries, loaded as make_usplace.jl loads SHA, so nothing is added to any environment.
# Nothing here makes a network call.
#
# What it holds:
#   - `checked(path, bytes, sha)`, the input check: a file whose size or SHA-256 differs from its pin is a stop, named;
#   - `extracted(zip, bytes, sha, member, dir)`, the zip check and extraction: the zip is checked as any input is,
#     then the one named member is extracted with p7zip_jll's 7-Zip into `dir` (a temporary directory), and that
#     member is what the script reads;
#   - `dbffields`, the Base-Julia dBASE III reader, copied unchanged from tools/v0_3_1/make_placebox.jl (v0.3.1 WP10),
#     with its helper `le16` (make_placebox.jl itself is not changed);
#   - `CUS_LIMITS` and `isptinbbox`, the continental-U.S. box and the inclusive point test of the notebook
#     (makeLogjam/notebooks/makeAggDemandData_good.ipynb, cells 6 and 29), and `iscus`, which applies it to every row.
#     The notebook writes the box with integer bounds and v0.2.9 (tools/add_iscus_v0_2_9.jl) with float bounds; a
#     Julia comparison of a Float64 with an Int64 is exact, so the two give the same answer, and `iscus` asserts that
#     they do on every row it is given;
#   - `drop_territories!`, the notebook's `deleteat!(df, df.STFIP .> 56)`: the rows of Puerto Rico and the island areas
#     dropped, the 50 states and the District of Columbia kept;
#   - `writetable`, the write step, on make_usplace.jl's pattern: the table is written by CSV.jl's writer (LF line
#     endings, each float in the shortest form that reads back as itself, no time stamp), read back with the column
#     types the script names (those of the committed .jls, makeLogjam/plans/v0_3_2/measurements/jls-types.tsv), a
#     `Symbol` column read as text and converted, and asserted `isequal` to the table built, column by column and type
#     for type; then the
#     read-back table is serialized as the .jls, which is read again and compared, and each file's SHA-256 and size
#     are printed.
# Added by PCV C1 for the county, CBSA and CSA scripts (make_uscounty.jl, make_uscbsa.jl, make_uscsa.jl):
#   - `COUNTY_INPUTS` and `countyinputs`, the pins of the three files those scripts read and their check, every file
#     checked before any is read;
#   - `countybase`, the county base of the notebook's cells 13 and 14, built in one function: the Census county
#     Gazetteer joined to the Census county centers of population, the territories dropped, in the Gazetteer's order;
#   - `list1table`, list 1 of the 2023 delineation files (cells 87 to 89): read, renamed by position, the territories
#     dropped, its Latin-1 text passed through byte for byte;
#   - `centlat` and `centlon`, the notebook's two centroid formulas, and `unique_or_missing`, its reducer for a CBSA's
#     CSA (cell 93);
#   - `cbsaframe`, the CBSA frame as cells 91 to 95 leave it, which the CBSA and the CSA scripts both build on.

using CSV, DataFrames, Serialization, SHA, p7zip_jll

# ---- run record ---------------------------------------------------------------------------------------------------
# the Julia and package versions, printed at the start of a run, for the run's record
runinfo() = println("julia ", VERSION, "  DataFrames ", pkgversion(DataFrames), "  CSV ", pkgversion(CSV))

# ---- the input check ----------------------------------------------------------------------------------------------
# `path` must be a file of `bytes` bytes with SHA-256 `sha`; anything else is a stop that names the file
function checked(path, bytes, sha)
    isfile(path) || error("STOP: no file $path")
    filesize(path) == bytes || error("STOP: $path is $(filesize(path)) bytes, not $bytes")
    h = bytes2hex(open(sha256, path))
    h == sha || error("STOP: $path has SHA-256 $h, not $sha")
    println("input  ", rpad(basename(path), 32), lpad(bytes, 10), " bytes  sha256 ", h)
    return path
end

# ---- the zip check and extraction ---------------------------------------------------------------------------------
# the zip checked against its pin, then its one member `member` extracted into `dir`; returns the member's path
function extracted(zip, bytes, sha, member, dir)
    checked(zip, bytes, sha)
    run(pipeline(`$(p7zip()) e $zip -o$dir $member -y`; stdout = devnull))
    path = joinpath(dir, member)
    isfile(path) || error("STOP: $zip has no member $member")
    return path
end

# ---- the dBASE reader (tools/v0_3_1/make_placebox.jl, unchanged) --------------------------------------------------
le16(v, i) = Int(ltoh(reinterpret(UInt16, v[i:i+1])[1]))

# the named text fields of a .dbf, in record order
function dbffields(dbf, path, want)
    dbf[1] == 0x03 || error("$path: dBASE version byte $(dbf[1]), not 3")
    nrec = Int(ltoh(reinterpret(UInt32, dbf[5:8])[1]))
    hlen, rlen = le16(dbf, 9), le16(dbf, 11)
    names, lens = String[], Int[]
    p = 33
    while dbf[p] != 0x0d
        push!(names, rstrip(String(dbf[p:p+10]), '\0'))
        push!(lens, Int(dbf[p+16]))
        p += 32
    end
    p == hlen || error("$path: the field descriptors end at $p, not at the header's length $hlen")
    1 + sum(lens) == rlen || error("$path: the fields do not fill a record")
    start = cumsum([2; lens])[1:end-1]                  # each field's first byte in a record (byte 1 is the flag)
    out = Dict(n => Vector{String}(undef, nrec) for n in want)
    for r in 1:nrec
        o = hlen + (r - 1) * rlen
        dbf[o + 1] == UInt8(' ') || error("$path: record $r is marked deleted")
        for n in want
            k = findfirst(==(n), names)
            k === nothing && error("$path: no field $n")
            out[n][r] = strip(String(dbf[o+start[k]:o+start[k]+lens[k]-1]))
        end
    end
    length(dbf) in (hlen + nrec * rlen, hlen + nrec * rlen + 1) || error("$path: $(length(dbf)) bytes, not its records'")
    return out, nrec
end

# ---- the continental-U.S. box and the inclusive point test --------------------------------------------------------
const CUS_LIMITS = ((-125, -65), (24, 50))             # ((LONmin, LONmax), (LATmin, LATmax)), the notebook's form
const CUS_LIMITS_V029 = ((-125.0, -65.0), (24.0, 50.0)) # the same box as tools/add_iscus_v0_2_9.jl writes it

# the notebook's test (cells 6 and 29): `pt` = (LON, LAT) lies in `bbox`, bounds included
isptinbbox(pt, bbox) = (pt[1] >= bbox[1][1] && pt[1] <= bbox[1][2] &&
                        pt[2] >= bbox[2][1] && pt[2] <= bbox[2][2])

# the box's four corners are in it and a point just outside each side is not
let ((x1, x2), (y1, y2)) = CUS_LIMITS
    inside = [(x1, y1), (x1, y2), (x2, y1), (x2, y2)]
    outside = [(prevfloat(Float64(x1)), y1), (nextfloat(Float64(x2)), y2),
               (x1, prevfloat(Float64(y1))), (x2, nextfloat(Float64(y2)))]
    all(p -> isptinbbox(p, CUS_LIMITS) && isptinbbox(p, CUS_LIMITS_V029), inside) ||
        error("the point test excludes a corner of the box")
    any(p -> isptinbbox(p, CUS_LIMITS) || isptinbbox(p, CUS_LIMITS_V029), outside) &&
        error("the point test includes a point outside the box")
end

# ISCUS for every row, the notebook's `map`; asserts that the integer and the float forms of the box agree on each row
function iscus(lon, lat)
    v = map((x, y) -> isptinbbox((x, y), CUS_LIMITS), lon, lat)
    v == map((x, y) -> isptinbbox((x, y), CUS_LIMITS_V029), lon, lat) ||
        error("the integer and the float forms of the box disagree on a point")
    return v
end

# ---- the territories ----------------------------------------------------------------------------------------------
# the notebook's `deleteat!(df, df.STFIP .> 56)`, on the column `col`; returns the number of rows dropped
function drop_territories!(df, col = :STFIP)
    k = df[!, col] .> 56
    deleteat!(df, k)
    return count(k)
end

# ---- the write step -----------------------------------------------------------------------------------------------
# the columns of `df` must be `cols` (name => element type), in order
function checkschema(df, cols, what)
    names(df) == first.(cols) || error("$what: the columns are $(names(df)), not $(first.(cols))")
    for (n, T) in cols
        eltype(df[!, n]) == T || error("$what: column $n is $(eltype(df[!, n])), not $T")
    end
end

# the table written as `<stem>.csv` and `<stem>.jls` in `out`; returns the two files' SHA-256s
function writetable(df, cols, out, stem)
    checkschema(df, cols, "the table")
    io = IOBuffer()
    CSV.write(io, df)
    b = take!(io)
    count(==(UInt8('\r')), b) == 0 || error("CR in the CSV")
    # the CSV read back with the .jls's column types: a Symbol column read as text and converted, a column that may
    # hold `missing` (which CSV.jl reads as a SentinelVector) made a Vector
    types = Dict{Symbol, Type}(Symbol(n) => (T === Symbol ? String : T) for (n, T) in cols)
    back = CSV.read(IOBuffer(copy(b)), DataFrame; ntasks = 1, types)
    for (n, T) in cols
        T === Symbol && (back[!, n] = Symbol.(back[!, n]))
        Missing <: T && (back[!, n] = Vector{T}(back[!, n]))
    end
    checkschema(back, cols, "the CSV read back")
    nrow(back) == nrow(df) || error("the CSV reads back as $(nrow(back)) rows, not $(nrow(df))")
    for n in names(df)
        if !isequal(back[!, n], df[!, n])
            r = findfirst(i -> !isequal(back[i, n], df[i, n]), 1:nrow(df))
            error("the CSV does not read back as the table: column $n, row $r: ",
                  repr(back[r, n]), ", not ", repr(df[r, n]))
        end
    end
    typeof.(eachcol(back)) == typeof.(eachcol(df)) || error("the CSV read back has other column types than the table")
    isequal(back, df) || error("the CSV does not read back as the table")
    csvp, jlsp = joinpath(out, stem * ".csv"), joinpath(out, stem * ".jls")
    write(csvp, b)
    serialize(jlsp, back)
    j = open(deserialize, jlsp)
    (isequal(j, back) && eltype.(eachcol(j)) == eltype.(eachcol(back))) || error("the .jls does not read back")
    hc, hj = bytes2hex(sha256(b)), bytes2hex(open(sha256, jlsp))
    println("wrote ", rpad(stem * ".csv", 16), lpad(nrow(df), 8), " rows  ", lpad(length(b), 10), " bytes  sha256 ", hc)
    println("wrote ", rpad(stem * ".jls", 16), " "^14, lpad(filesize(jlsp), 10), " bytes  sha256 ", hj)
    return hc, hj
end

# ---- the county inputs (PCV C1) -----------------------------------------------------------------------------------
# The three files the county, CBSA and CSA scripts read, file => (bytes, SHA-256), pinned once here for the three;
# each script's header says what each file is, where the Census publishes it and how list 1 was saved. A new release
# is read by putting its files' names, sizes and SHA-256s here.
const GAZ_CO, CENPOP_CO, LIST1 = "2020_Gaz_counties_national.txt", "CenPop2020_Mean_CO.txt", "list1_2023.csv"
const COUNTY_INPUTS = Dict(
    GAZ_CO    => (647_629, "0f309672a9aa8b1bd34cbcb62d84e7e1bdbb91ceb977f1cbc9d25ab85668c13f"),
    CENPOP_CO => (171_276, "4f754a3bda9714e5820d73bfac44ef1dab2b8c371f6c136305474cda7a752014"),
    LIST1     => (248_701, "c54113d11a3794040bf8418a22873c3a07372c41d4ed89dccd3a41ec661e345d"))

# the three files in `dir`, each checked against its pin before any of them is read; returns their paths
function countyinputs(dir)
    p(name) = checked(joinpath(dir, name), COUNTY_INPUTS[name]...)
    return (gaz = p(GAZ_CO), cenpop = p(CENPOP_CO), list1 = p(LIST1))
end

# each element of `v` below the next
strictly_ascending(v) = all(i -> v[i] < v[i+1], 1:length(v)-1)

# ---- the county base (cells 13 and 14) ----------------------------------------------------------------------------
# The county base: the county Gazetteer (tab-separated) and the county centers of population, joined on GEOID, which
# the centers' file gives as STATEFP * 1000 + COUNTYFP (cell 13, an inner join); the columns `STFIP` (STATEFP),
# `COFIP` (COUNTYFP), `NAME` (COUNAME), `ST` (USPS), `LAT` (LATITUDE), `LON` (LONGITUDE), `POP` (POPULATION), `ALAND`
# (ALAND_SQMI) and `AWATER` (AWATER_SQMI) (cell 13); the rows with `STFIP` above 56 (Puerto Rico) dropped (cell 14).
# The notebook read a CSV conversion of the Gazetteer; the Census .txt read here gives the same base, value for value
# and type for type (v0.3.2 C0, P4). Both files are in ascending GEOID order and every county of each joins (asserted);
# the join is made in the Gazetteer's order (`order = :left`) and asserted to be in it.
function countybase(gazpath, cenpoppath)
    gz = DataFrame(CSV.File(gazpath; delim = '\t'))
    cp = DataFrame(CSV.File(cenpoppath))
    cp.GEOID = cp.STATEFP * 1000 + cp.COUNTYFP
    eltype(gz.GEOID) == eltype(cp.GEOID) == Int64 || error("a county GEOID column is not Int64")
    strictly_ascending(gz.GEOID) || error("the county Gazetteer is not in ascending GEOID order")
    strictly_ascending(cp.GEOID) || error("the county centers of population are not in ascending GEOID order")
    df = innerjoin(gz, cp, on = :GEOID, order = :left)
    nrow(df) == nrow(gz) == nrow(cp) ||
        error("of $(nrow(gz)) Gazetteer and $(nrow(cp)) centers' counties, $(nrow(df)) join; not every county joins")
    strictly_ascending(df.GEOID) || error("the joined counties are not in the Gazetteer's order")
    select!(df, :STATEFP => :STFIP, :COUNTYFP => :COFIP, :COUNAME => :NAME, :USPS => :ST,
            :LATITUDE => :LAT, :LONGITUDE => :LON, :POPULATION => :POP,
            :ALAND_SQMI => :ALAND, :AWATER_SQMI => :AWATER)
    nterr = drop_territories!(df)
    println("county base: ", nrow(df) + nterr, " counties joined (every county of both files); ", nterr,
            " of Puerto Rico dropped, ", nrow(df), " kept, in the Gazetteer's order")
    return df
end

# ---- list 1 (cells 87 to 89) --------------------------------------------------------------------------------------
# list 1's column names as the Census workbook has them (cell 87's output) and the names cell 88 gives them, by position
const LIST1_HEADER = ["CBSA Code", "Metropolitan Division Code", "CSA Code", "CBSA Title",
                      "Metropolitan/Micropolitan Statistical Area", "Metropolitan Division Title", "CSA Title",
                      "County/County Equivalent", "State Name", "FIPS State Code", "FIPS County Code",
                      "Central/Outlying County"]
const LIST1_NAMES = ["CBSA", "METDIV", "CSA", "CBSA_TITLE", "M_MSA", "METDIV_TITLE", "CSA_TITLE",
                     "CONAME", "STNAME", "STFIP", "COFIP", "CEN_OUT"]

# List 1 read as CSV.jl reads it (cell 87), its columns renamed by position (cell 88), the rows with `STFIP` above 56
# (Puerto Rico) dropped (cell 89). The file is Latin-1 text; CSV.jl reads a text field's bytes as they are and its
# writer writes them as they are, so a title's bytes reach the table unchanged (v0.3.2 C0, P1). The count of titles
# that are not UTF-8 is printed. No county is named twice (asserted), so each join on (STFIP, COFIP) keeps one row
# per county.
function list1table(path)
    df = DataFrame(CSV.File(path))
    names(df) == LIST1_HEADER || error("list 1's columns are $(names(df)), not $LIST1_HEADER")
    rename!(df, Dict(zip(names(df), LIST1_NAMES)))
    nterr = drop_territories!(df)
    allunique(zip(df.STFIP, df.COFIP)) || error("list 1 names a county twice")
    nb = count(!isvalid, unique(df.CBSA_TITLE))
    nc = count(!isvalid, unique(skipmissing(df.CSA_TITLE)))
    println("list 1: ", nrow(df) + nterr, " rows; ", nterr, " of Puerto Rico dropped, ", nrow(df), " kept; ",
            nb, " CBSA titles and ", nc, " CSA titles carry a Latin-1 byte (not UTF-8), passed through as read")
    return df
end

# ---- the centroids (cell 93) --------------------------------------------------------------------------------------
# An area's center is two population-weighted means of its parts' points, the notebook's two formulas as it writes
# them (cells 93 and 102, and the three-digit ZIP cells): the latitude weighted by the population `w`, the longitude
# weighted by the population times the cosine of the part's latitude. `sum` is Base's, as in the notebook (round
# `v032c0`, card `c0j113`). Its order of addition sets a center's last digit: Julia 1.12.6 gives the committed tables
# bit for bit, while Julia 1.13 adds a vector of 16 or more terms in a different order, so on 1.13 the center of an
# area of 16 or more parts may differ in its last digit. The scripts that use these record the rows that do.
centlat(w, y) = sum(w .* y) / sum(w)
centlon(w, x, y) = sum(w .* x .* cos.(y .* π / 180)) / sum(w .* cos.(y .* π / 180))

# the notebook's reducer for a CBSA's CSA (cell 93): the one CSA its counties name, or `missing` for none or two
unique_or_missing(x) = length(unique(skipmissing(x))) == 1 ? first(skipmissing(x)) : missing

# ---- the CBSA frame (cells 91 to 95) ------------------------------------------------------------------------------
# The CBSA frame as the notebook's cells 91 to 95 leave it, before v0.2.8's changes: list 1 joined to the county base
# on (STFIP, COFIP) (cell 91, an inner join), grouped by CBSA (cell 92) and combined (cell 93): `NAME` the CBSA title,
# `LAT` and `LON` the center (`centlat`, `centlon`), `POP`, `ALAND` and `AWATER` the counties' sums, `M_MSA` the kind of
# area, `CSA` by `unique_or_missing`; the CBSAs of population 0 dropped (cell 93); `ISCUS` from the center (cells 94
# and 95). make_uscbsa.jl writes this frame after v0.2.8's changes; make_uscsa.jl groups it by CSA, as cell 100 reads
# it. Returns the frame and the join (cell 100 also reads the join's CSA titles).
# The order, made explicit: the join in the county base's order (`order = :right`), which is the Gazetteer's
# (asserted); the CBSAs in the order each first appears among those counties (`sort = false`, asserted); each CBSA's
# counties in that order, which is the order of the sums. One row per CBSA (asserted): each has one title and one kind.
function cbsaframe(base, l1)
    j = innerjoin(l1, base, on = [:STFIP, :COFIP], order = :right)
    strictly_ascending(j.STFIP .* 1000 .+ j.COFIP) || error("the joined counties are not in the county base's order")
    un = antijoin(l1, base, on = [:STFIP, :COFIP])
    println("CBSA join: ", nrow(j), " counties of list 1 join the county base; ", nrow(un), " rows of list 1 join ",
            "no county of the base: ", join(["$(r.STFIP)/$(r.COFIP)" for r in eachrow(un)], ", "))
    gdf = groupby(j, :CBSA; sort = false)
    df = combine(gdf, :CBSA_TITLE => unique => :NAME, [:POP, :LAT] => centlat => :LAT,
                 [:POP, :LON, :LAT] => centlon => :LON, :POP => sum => :POP, :ALAND => sum => :ALAND,
                 :AWATER => sum => :AWATER, :M_MSA => unique => :M_MSA, :CSA => unique_or_missing => :CSA)
    allunique(df.CBSA) || error("a CBSA has two titles or two kinds in list 1, so it has two rows")
    df.CBSA == unique(j.CBSA) || error("the CBSAs are not in the order each first appears among the counties")
    ng = nrow(df)
    filter!(r -> r.POP > 0, df)
    df.ISCUS = iscus(df.LON, df.LAT)
    println("CBSA frame: ", ng, " CBSAs, in the order each first appears among the counties; ", ng - nrow(df),
            " of population 0 dropped, ", nrow(df), " kept")
    return df, j
end
