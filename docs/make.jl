using DragonsUtils
using Documenter

DocMeta.setdocmeta!(DragonsUtils, :DocTestSetup, :(using DragonsUtils); recursive=true)

makedocs(;
    modules=[DragonsUtils],
    authors="Lucas Valenzuela",
    repo="https://gitlab.com/juliacosmosims/DragonsUtils.jl/blob/{commit}{path}#{line}",
    sitename="DragonsUtils.jl",
    format=Documenter.HTML(;
        prettyurls=get(ENV, "CI", "false") == "true",
        canonical="https://juliacosmosims.gitlab.io/DragonsUtils.jl",
        edit_link="main",
        assets=String[],
    ),
    pages=[
        "Home" => "index.md",
    ],
)
