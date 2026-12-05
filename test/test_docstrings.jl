# Docstring test (v0.3.3, CR 65 and CR 66; MakePlan D7): a docstring states what a function does, with no development
# notes. Every docstring of every exported and public name, the extensions' included, is read as written and divided at
# its first `# Extended help` heading. Text before it (what `?name` prints) must carry none of the barred kinds below;
# the kinds that are barred everywhere are also searched inside `# Extended help`. Matlog lineage, `.m` names and
# version history may stand in the extended view.
#
# Reports: LOGJAM_DOCSTRING_REPORT names a file to receive every finding, pending ones included, as TSV (name,
# signature, source file, section, kind, matched text). With it unset nothing is written and only failures are printed.

using Test
using Logjam

const _DOC_EXTENSIONS = (:LogjamJuMPExt, :LogjamMakieExt, :LogjamMapExt, :LogjamNominatimExt, :LogjamOSMExt)

# The patterns: case-sensitive and bounded, so that a word containing one does not match.
const _DOC_EVERYWHERE = [
    (:tracking_id, r"\((?:[A-Z]{1,4}\d+[a-z]?|CR \d+)(?=[,;)\s])"),
    (:tracking_id, r"`[A-Z]{1,4}\d+[a-z]?`"),
    (:tracking_id, r"\b[A-Z]{1,4}\d+[a-z]?_\w+"),
    (:change_request, r"\bCR\s*\d+"),
    (:lecture, r"\b[Ll]ectures?\s+\d"),
    (:course, r"\bISE\s?\d{3}\b"),
    (:course, r"\bICA\b"),
    (:course, r"\bcourse calls\b"),
    (:homework, r"\bHW\s*\d"),
    (:homework, r"\b[Hh]omework\b"),
    (:code_block, r"\bCode block \d"),
    (:example_number, r"\bEx\.\s*\d"),
    (:assumption_letter, r"\b[Aa]ssumptions?\s+\([a-z]\)"),
    (:plan_reference, r"\b(?:MakePlan|ConstructionPlan)\b"),
    (:plan_reference, r"\b[Rr]ulings?\s+(?:of\s+|on\s+)?(?:\d{4}-\d{2}-\d{2}|\d{1,2}/\d{1,2}(?:/\d{2,4})?|[A-Z][a-z]+\.? \d{1,2})"),
    (:plan_reference, r"\bWP\s?\d+"),
]
const _DOC_BEFORE_ONLY = [
    (:version_tag, r"\bv\d+\.\d+(?:\.\d+)?\b"),
    (:matlab_file, r"\b\w+\.m\b"),
    (:matlog, r"\bMatlog\b"),
    (:deprecation_history, r"\bwas:"),
    (:deprecation_history, r"\bformerly\b"),
    (:deprecation_history, r"\brenamed from\b"),
]

# Data-product names that look like an ID and are not a note; a match is skipped when its text, stripped of the
# parenthesis, comma or backticks around it, is an entry here. Fixed at component 1 from the v0.3.2 matches.
const _DOC_ALLOW = Dict{String,String}(
    "FAF5" => "Freight Analysis Framework, version 5: the data product's name",
    "ZCTA5" => "Census ZIP Code Tabulation Area, five digits: the data product's name",
    "ZCTA3" => "Census ZIP Code Tabulation Area, first three digits: the data product's name",
    "FAF5_IDX" => "the FAF5 node map's key column, named for the data product (matches the pin-name shape)",
    "JSON3" => "the JSON3 package's name (matches the tracking-ID shape in backticks)",
)

_docstrip(s) = strip(s, ['(', ')', '`', ',', ';', ' '])

# The findings of one docstring's text, as (section, kind, text); section is :before or :extended.
function docfindings(text::AbstractString)
    m = match(r"^#+[ \t]*Extended help[ \t]*$"m, text)
    before = m === nothing ? text : text[1:prevind(text, m.offset)]
    extended = m === nothing ? "" : text[m.offset:end]
    out = NamedTuple{(:section, :kind, :text),Tuple{Symbol,Symbol,String}}[]
    scan(str, pats, section) = for (kind, pat) in pats, mt in eachmatch(pat, str)
        haskey(_DOC_ALLOW, _docstrip(mt.match)) && continue
        push!(out, (section = section, kind = kind, text = String(mt.match)))
    end
    scan(before, vcat(_DOC_EVERYWHERE, _DOC_BEFORE_ONLY), :before)
    scan(extended, _DOC_EVERYWHERE, :extended)
    return out
end

# A signature as printed in findings and in PENDING: the compiler's numbered type variables (var"#s69") are written T,
# and module prefixes are dropped, since whether Julia prints `DataFrames.AbstractDataFrame` or `AbstractDataFrame`
# depends on what the running session has loaded.
_docsig(sig) = replace(string(sig), r"var\"#s\d+\"" => "T", r"\b[A-Z][A-Za-z0-9_]*\.(?=[A-Z])" => "")

# Every documented method of every exported and public name: (name, signature, source file, text). Docstrings are
# stored in the module where they were written, so Logjam and each extension are read.
function logjam_docstrings()
    exts = [Base.get_extension(Logjam, e) for e in _DOC_EXTENSIONS]
    all(!isnothing, exts) || error("extensions not loaded: ",
        join([e for (e, x) in zip(_DOC_EXTENSIONS, exts) if x === nothing], ", "))
    pub = Set(names(Logjam))
    root = pkgdir(Logjam)
    rows = NamedTuple{(:name, :sig, :file, :text),Tuple{String,String,String,String}}[]
    for mod in (Logjam, exts...), (b, multidoc) in Base.Docs.meta(mod)
        b.mod === Logjam && b.var in pub || continue
        for (sig, d) in multidoc.docs
            text = length(d.text) == 1 && d.text[1] isa AbstractString ? String(d.text[1]) : string(Base.Docs.parsedoc(d))
            path = get(d.data, :path, "")
            file = isempty(path) ? "?" : replace(relpath(path, root), '\\' => '/')
            push!(rows, (name = String(b.var), sig = sig === Union{} ? "(all methods)" : _docsig(sig), file = file, text = text))
        end
    end
    sort!(rows, by = r -> (r.file, r.name, r.sig))
    return rows
end

# Each component removes its own entries as it cleans its docstrings, and the list is deleted, empty, at the end of
# component 5b. A pending docstring is tested with @test_broken, so one that comes out clean fails as an unexpected
# pass and the list cannot go stale. Entries: (name, signature as printed here, source file).
const PENDING = Tuple{String,String,String}[
    ("Logjam", "(all methods)", "src/Logjam.jl"),
    ("dcf", "(all methods)", "src/Logjam.jl"),
    ("usplace", "Tuple{}", "src/datatools.jl"),
    ("usstate", "Tuple{}", "src/datatools.jl"),
    ("uszcta3", "Tuple{}", "src/datatools.jl"),
    ("uszcta5", "Tuple{}", "src/datatools.jl"),
    ("prt", "Tuple{AbstractMatrix}", "src/displaytools.jl"),
    ("snapvals", "Tuple{Any}", "src/displaytools.jl"),
    ("thousands", "Tuple{Real}", "src/displaytools.jl"),
    ("d1", "Tuple{Any, Any}", "src/disttools.jl"),
    ("d2", "Tuple{Any, Any}", "src/disttools.jl"),
    ("dgc", "Tuple{Any, Any}", "src/disttools.jl"),
    ("dgca", "Tuple{AbstractMatrix, AbstractMatrix, AbstractVector}", "src/disttools.jl"),
    ("dists", "Union{Tuple{AbstractMatrix, AbstractMatrix}, Tuple{AbstractMatrix, AbstractMatrix, Any}}", "src/disttools.jl"),
    ("usrdlink", "Tuple{}", "src/faf5net.jl"),
    ("usrdnode", "Tuple{}", "src/faf5net.jl"),
    ("loc2lonlat", "Tuple{AbstractDataFrame}", "src/geocode.jl"),
    ("loc2lonlat", "Tuple{AbstractString}", "src/geocode.jl"),
    ("loc2lonlat", "Tuple{AbstractVector{<:AbstractString}}", "src/geocode.jl"),
    ("loc2lonlat", "Tuple{Integer}", "src/geocode.jl"),
    ("lonlat", "Tuple{AbstractDataFrame}", "src/geocode.jl"),
    ("lonlat2loc", "Union{Tuple{AbstractVector}, Tuple{AbstractVector, AbstractDataFrame}}", "src/geocode.jl"),
    ("pi0", "Tuple{Any, Any, Any}", "src/invtools.jl"),
    ("pi0", "Tuple{Any, Any}", "src/invtools.jl"),
    ("poissarr", "Union{Tuple{Any}, Tuple{Any, Any}}", "src/invtools.jl"),
    ("poissoncdf", "Tuple{Any, Any}", "src/invtools.jl"),
    ("qbar", "Tuple{Any, Any, Any}", "src/invtools.jl"),
    ("qbar", "Tuple{Any, Any}", "src/invtools.jl"),
    ("ala", "Tuple{Any, Any, Any}", "src/loctools.jl"),
    ("binpack", "(all methods)", "src/loctools.jl"),
    ("pmedian", "Tuple{Any, Any}", "src/loctools.jl"),
    ("randX", "Union{Tuple{AbstractMatrix}, Tuple{AbstractMatrix, Int64}}", "src/loctools.jl"),
    ("ufl", "Tuple{Any, Any}", "src/loctools.jl"),
    ("ufladd", "Tuple{Any, Any}", "src/loctools.jl"),
    ("ufldrop", "Tuple{Any, Any}", "src/loctools.jl"),
    ("uflxchg", "Tuple{Any, Any, AbstractVector{<:Integer}}", "src/loctools.jl"),
    ("wcentroid", "Tuple{Any, Any, Any}", "src/loctools.jl"),
    ("aligntext", "Tuple{Any, Any, Any, AbstractVector}", "src/maptools.jl"),
    ("ldlabel", "Tuple{Integer, Any}", "src/maptools.jl"),
    ("makemap", "(all methods)", "src/maptools.jl"),
    ("makemap", "Tuple{Any, Union{Nothing, Tuple{T, T} where T<:Real, AbstractVector{<:Real}}, Union{Nothing, Tuple{T, T} where T<:Real, AbstractVector{<:Real}}}", "src/maptools.jl"),
    ("makemap", "Tuple{Tuple{Tuple{Real, Real}, Tuple{Real, Real}}}", "src/maptools.jl"),
    ("mapbbox", "Tuple{AbstractString}", "src/maptools.jl"),
    ("mapbbox", "Tuple{Symbol}", "src/maptools.jl"),
    ("mapbbox", "Tuple{Tuple{Tuple{Real, Real}, Tuple{Real, Real}}}", "src/maptools.jl"),
    ("plotroute!", "(all methods)", "src/maptools.jl"),
    ("plotshmt!", "(all methods)", "src/maptools.jl"),
    ("usstates", "Tuple{}", "src/maptools.jl"),
    ("_osm_cache_path", "Tuple{NTuple{4, Real}, AbstractString}", "src/osmtools.jl"),
    ("_osm_snap_bbox", "Tuple{NTuple{4, Real}}", "src/osmtools.jl"),
    ("osm_roads", "Tuple{Tuple{Tuple{Real, Real}, Tuple{Real, Real}}}", "src/osmtools.jl"),
    ("addconnectors", "Tuple{AbstractDataFrame, AbstractDataFrame, AbstractVector, AbstractVector}", "src/roadtools.jl"),
    ("cropnetwork", "Tuple{AbstractDataFrame, AbstractDataFrame, Tuple{Tuple{Real, Real}, Tuple{Real, Real}}}", "src/roadtools.jl"),
    ("links2graph", "Tuple{AbstractDataFrame}", "src/roadtools.jl"),
    ("pathroads", "Tuple{AbstractVector{<:Integer}, AbstractDataFrame}", "src/roadtools.jl"),
    ("shortestpaths", "Tuple{AbstractSimpleWeightedGraph, Integer}", "src/roadtools.jl"),
    ("shortestpaths", "Tuple{Any, Any, Integer}", "src/roadtools.jl"),
    ("thin", "Tuple{AbstractDataFrame, AbstractDataFrame}", "src/roadtools.jl"),
    ("tracepath", "Tuple{AbstractVector{<:AbstractVector{<:Integer}}, Integer, Integer}", "src/roadtools.jl"),
    ("x2ln", "Tuple{AbstractVector{<:Integer}, AbstractVector{<:Integer}, AbstractVector{<:Real}}", "src/roadtools.jl"),
    ("TSP", "(all methods)", "src/routetools.jl"),
    ("mincostinsert", "Tuple{Any, AbstractVector, Any}", "src/routetools.jl"),
    ("pairwisesavings", "Tuple{Any, Any}", "src/routetools.jl"),
    ("rte2idx", "Tuple{AbstractVector{<:Integer}}", "src/routetools.jl"),
    ("rte2ldmx", "Tuple{AbstractVector}", "src/routetools.jl"),
    ("rte2loc", "Union{Tuple{Any, Any}, Tuple{Any, Any, Any}}", "src/routetools.jl"),
    ("rteTC", "Union{Tuple{Any, Any, Any}, NTuple{4, Any}}", "src/routetools.jl"),
    ("rtesegsum", "Tuple{AbstractVector{<:Integer}, AbstractVector}", "src/routetools.jl"),
    ("savings", "Tuple{Any, Any}", "src/routetools.jl"),
    ("scanTW", "NTuple{4, Any}", "src/routetools.jl"),
    ("sh2rte", "Tuple{AbstractVector{<:Integer}, AbstractVector{<:AbstractVector{<:Integer}}}", "src/routetools.jl"),
    ("subtours", "Tuple{AbstractVector{<:Integer}}", "src/routetools.jl"),
    ("twoopt", "Tuple{AbstractVector, AbstractMatrix}", "src/routetools.jl"),
    ("twoopt", "Tuple{AbstractVector{<:AbstractVector{<:Integer}}, Any}", "src/routetools.jl"),
    ("twoopt", "Tuple{Any, Any}", "src/routetools.jl"),
    ("aggshmt", "Tuple{DataFrame}", "src/transtools.jl"),
    ("charge_ltl", "Tuple{Any, Any, Any}", "src/transtools.jl"),
    ("charge_tl", "Tuple{Any, Any, Any}", "src/transtools.jl"),
    ("charge_tl", "Tuple{Real, Any}", "src/transtools.jl"),
    ("maxpayld", "Tuple{Real, Any}", "src/transtools.jl"),
    ("minTLC", "Union{Tuple{AbstractDataFrame}, Tuple{AbstractDataFrame, Any}, Tuple{AbstractDataFrame, Any, Any}}", "src/transtools.jl"),
    ("minTLC", "Union{Tuple{Any}, Tuple{Any, Any}, Tuple{Any, Any, Any}}", "src/transtools.jl"),
    ("mincharge_tl", "Tuple{Union{NamedTuple, DataFrameRow}}", "src/transtools.jl"),
    ("qmax_ltl", "Tuple{Any}", "src/transtools.jl"),
    ("shtr", "(all methods)", "src/transtools.jl"),
    ("totlogcost", "NTuple{6, Any}", "src/transtools.jl"),
]

@testset "docstrings: the controls" begin
    # one per barred kind, before `# Extended help`
    before_cases = [
        (:version_tag, "Adds up.\n\nAdded in v0.3.1 for the course."),
        (:tracking_id, "Adds up (A5)."),
        (:tracking_id, "Adds up (K7a, K8)."),
        (:tracking_id, "Adds up (LOC8)."),
        (:tracking_id, "Adds up (CR 12)."),
        (:tracking_id, "Adds up, see `I5`."),
        (:tracking_id, "Adds up; pinned as N2_agg_q."),
        (:change_request, "Adds up, as CR 65 asks."),
        (:lecture, "Adds up, as in Lecture 4.2."),
        (:lecture, "Adds up, as in lecture 4."),
        (:lecture, "Adds up, as in Lectures 4 and 5."),
        (:course, "Adds up for ISE 453."),
        (:course, "Adds up for ISE754."),
        (:course, "Adds up as the ICA does."),
        (:course, "Adds up as the course calls it."),
        (:homework, "Adds up, as in HW 5."),
        (:homework, "Adds up, as in HW5."),
        (:homework, "Adds up, as the homework does."),
        (:code_block, "Adds up, as in Code block 7."),
        (:example_number, "Adds up, as in Ex. 3."),
        (:matlab_file, "Adds up like pmedian.m does."),
        (:matlog, "Adds up like Matlog does."),
        (:assumption_letter, "Adds up under assumption (c)."),
        (:assumption_letter, "Adds up under assumptions (a) and (b)."),
        (:plan_reference, "Adds up per the MakePlan."),
        (:plan_reference, "Adds up per the ConstructionPlan."),
        (:plan_reference, "Adds up per the ruling of 2026-12-05."),
        (:plan_reference, "Adds up per WP 3."),
        (:plan_reference, "Adds up per WP3."),
        (:deprecation_history, "Adds up; was: a different call."),
        (:deprecation_history, "Adds up. It was: a different call."),
        (:deprecation_history, "Adds up, formerly `plus`."),
        (:deprecation_history, "Adds up, renamed from `plus`."),
    ]
    for (kind, body) in before_cases
        fs = docfindings(body)
        @test any(f -> f.kind == kind && f.section == :before, fs)
    end
    # one per kind barred everywhere, inside `# Extended help`
    extended_cases = [
        (:tracking_id, "(A5)"), (:tracking_id, "(CR 12)"), (:tracking_id, "`I5`"), (:tracking_id, "N2_agg_q"),
        (:change_request, "CR 65"), (:lecture, "Lecture 4.2"), (:lecture, "lecture 4"),
        (:course, "ISE 453"), (:course, "ICA"), (:course, "course calls"),
        (:homework, "HW 5"), (:homework, "homework"), (:code_block, "Code block 7"), (:example_number, "Ex. 3"),
        (:assumption_letter, "assumption (c)"), (:plan_reference, "MakePlan"), (:plan_reference, "ConstructionPlan"),
        (:plan_reference, "ruling of 2026-12-05"), (:plan_reference, "WP 3"),
    ]
    for (kind, note) in extended_cases
        fs = docfindings("Adds up.\n\n# Extended help\n\nSee $note for the history.")
        @test any(f -> f.kind == kind && f.section == :extended, fs)
    end
    # the clean docstring: Matlog lineage and version notes inside `# Extended help`; allowlisted names and ordinary
    # words near the patterns before it
    clean = """
        Adds up the LTL and TL charges of a version of the FAF5 and ZCTA5 tables (ZCTA3 too) for an example.

        An Extended view follows; each line of the formulation is labeled (a), (b) and (c).

        # Extended help

        Ported from Matlog's pmedian.m; added in v0.3.1 and formerly named `plus`.
        """
    @test isempty(docfindings(clean))
    # a word that contains a pattern does not match
    @test isempty(docfindings("Uses the revised ruling model, the CRC check and the TCP9 parser's results."))
end

@testset "docstrings: every exported and public name" begin
    docs = logjam_docstrings()
    @test length(docs) >= 118
    pending = Set(PENDING)
    found = Set((d.name, d.sig, d.file) for d in docs)
    @test pending ⊆ found
    report = get(ENV, "LOGJAM_DOCSTRING_REPORT", "")
    io = isempty(report) ? nothing : open(report, "w")
    io === nothing || println(io, join(["name", "signature", "file", "section", "kind", "matched"], '\t'))
    for d in docs
        fs = docfindings(d.text)
        if io !== nothing
            for f in fs
                println(io, join([d.name, d.sig, d.file, f.section, f.kind, replace(f.text, '\t' => ' ', '\n' => ' ')], '\t'))
            end
        end
        if (d.name, d.sig, d.file) in pending
            isempty(fs) && println(stderr, "docstring is clean but listed in PENDING: ", d.name, " ", d.sig, " [", d.file, "]")
            @test_broken isempty(fs)
        else
            isempty(fs) || for f in fs
                println(stderr, "docstring finding: ", d.name, " ", d.sig, " [", d.file, "] ", f.section, " ", f.kind, ": ", f.text)
            end
            @test isempty(fs)
        end
    end
    io === nothing || close(io)
end
