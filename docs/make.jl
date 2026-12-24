using DragonsUtils
using Documenter
using DocumenterInterLinks

include("doctestsetup.jl")

links = InterLinks(
    "Julia" => "https://docs.julialang.org/en/v1/",
    "CosmoParticleUtils" => "https://lucasvalenzuela.github.io/CosmoParticleUtils.jl/stable/",
)

makedocs(;
    plugins=[links],
    modules=[DragonsUtils],
    checkdocs=:public,
    authors="Lucas Valenzuela",
    sitename="DragonsUtils.jl",
    format=Documenter.HTML(;
        prettyurls=get(ENV, "CI", "false") == "true",
        canonical="https://lucasvalenzuela.github.io/DragonsUtils.jl",
        edit_link="main",
        assets=String[],
    ),
    pages=["Home" => "index.md"],
)

deploydocs(; repo="github.com/lucasvalenzuela/DragonsUtils.jl", devbranch="main")
