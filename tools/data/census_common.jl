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
