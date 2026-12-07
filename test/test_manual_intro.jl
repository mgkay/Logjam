# The manual's introduction, the list at the top of docs/src/index.md, held to the manual's sections. The list
# missed v0.3.1's inventory functions, U.S. road network and TSP for three releases, because nothing tied it to the
# sections it summarizes. Three checks, run on every pull request:
#
# 1. Every exported or public name has an @docs entry in the manual. The docs build checks this too
#    (`checkdocs = :public`), but it runs only on release tags; here a new function that the manual lacks fails at
#    once, which brings it into a section and so under check 3.
# 2. Every section of the manual that documents functions has an entry in the list that links to it
#    (`[Label](@ref Section-Anchor)`): a new section fails until the list has an entry for it.
# 3. The names each section documents are those recorded in docs/manual-intro-checked.txt, the record of the last
#    time the list was read against the sections. A function added to, moved between or removed from the sections
#    fails until the list has been read again, brought up to date where it no longer describes its section, and the
#    record replaced by the lines the failure prints. The record changes only by that step, so the failure is the
#    reminder to reread the list.
using Test
using Logjam

const _MANUAL = joinpath(@__DIR__, "..", "docs", "src", "index.md")
const _RECORD = joinpath(@__DIR__, "..", "docs", "manual-intro-checked.txt")

# Documenter's anchor for a heading: its words joined by hyphens.
_anchor(heading) = replace(strip(replace(heading, '`' => "")), r"\s+" => "-")

# The introduction's list (the bullet lines before the first level-2 heading) and the manual's sections: each
# level-2 heading with the names its @docs blocks document, its level-3 subsections' included. A heading inside a
# fenced block is code, not a heading.
function _manual(lines)
    intro = String[]
    secs = Pair{String,Vector{String}}[]
    fence = ""
    for l in lines
        if isempty(fence) && startswith(l, "```")
            fence = startswith(l, "```@docs") ? "docs" : "other"
        elseif !isempty(fence) && startswith(l, "```")
            fence = ""
        elseif fence == "docs"
            isempty(strip(l)) || isempty(secs) || push!(last(secs).second, String(strip(l)))
        elseif isempty(fence) && (m = match(r"^## (.+?)\s*$", l)) !== nothing
            push!(secs, String(m[1]) => String[])
        elseif isempty(fence) && isempty(secs) && startswith(l, "- ")
            push!(intro, l)
        end
    end
    # The module's own docstring is a section of its own, and not one of functions.
    return intro, filter(s -> !isempty(s.second) && s.first != "The Module", secs)
end

_record_lines(secs) = [s.first * ": " * join(s.second, " ") for s in secs]

function _read_record(path)
    rec = Dict{String,Set{String}}()
    isfile(path) || return rec
    for l in eachline(path)
        (isempty(strip(l)) || startswith(l, "#")) && continue
        k, v = split(l, ": "; limit = 2)
        rec[String(k)] = Set(split(v))
    end
    return rec
end

@testset "the manual's introduction" begin
    intro, secs = _manual(readlines(_MANUAL))
    documented = Set(replace(n, r"^Logjam\." => "") for s in secs for n in s.second)

    @testset "every exported or public name is in the manual" begin
        missing_names = sort([string(n) for n in names(Logjam) if n != :Logjam && string(n) ∉ documented])
        isempty(missing_names) || @error "Not in the manual (docs/src/index.md has no @docs entry for them): " *
                                         join(missing_names, ", ") * ". Add each to the section it belongs to."
        @test isempty(missing_names)
    end

    @testset "every section has an entry in the list that links to it" begin
        refs = Set(m[1] for l in intro for m in eachmatch(r"\(@ref ([^)\s]+)\)", l))
        unlisted = [s.first for s in secs if _anchor(s.first) ∉ refs]
        isempty(unlisted) || @error "The list at the top of docs/src/index.md has no entry linking to " *
                                    join(unlisted, ", ") * ". Add one: - **[Label](@ref " *
                                    _anchor(first(unlisted)) * ")**: what the section's functions do."
        @test isempty(unlisted)
    end

    @testset "the list was read against the sections' functions" begin
        rec = _read_record(_RECORD)
        now = Dict(s.first => Set(s.second) for s in secs)
        changes = String[]
        for k in sort(collect(union(keys(rec), keys(now))))
            a, b = get(rec, k, Set{String}()), get(now, k, Set{String}())
            added, gone = sort(collect(setdiff(b, a))), sort(collect(setdiff(a, b)))
            isempty(added) || push!(changes, "  $k: added " * join(added, ", "))
            isempty(gone) || push!(changes, "  $k: no longer " * join(gone, ", "))
        end
        isempty(changes) || @error "The manual's sections changed since its introduction was last read against " *
            "them:\n" * join(changes, "\n") * "\nRead the list at the top of docs/src/index.md against these " *
            "sections and bring it up to date, then replace the lines of docs/manual-intro-checked.txt below its " *
            "header with:\n" * join(_record_lines(secs), "\n")
        @test isempty(changes)
    end
end
