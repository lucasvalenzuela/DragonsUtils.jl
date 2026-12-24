using DragonsUtils
using Documenter

include("doctestsetup.jl")

makedocs(;
    modules=[DragonsUtils],
    authors="Lucas Valenzuela",
    sitename="DragonsUtils.jl",
    format=Documenter.HTML(;
        prettyurls=get(ENV, "CI", "false") == "true",
        canonical="https://lucasvalenzuela.github.io/DragonsUtils.jl",
        edit_link="main",
        assets=String[],
    ),
    pages=[
        "Home" => "index.md",
    ],
)

deploydocs(; repo="github.com/lucasvalenzuela/DragonsUtils.jl", devbranch="main")
