using DragonsUtils
using Documenter

DocMeta.setdocmeta!(DragonsUtils, :DocTestSetup, :(using DragonsUtils); recursive=true)

makedocs(;
    modules=[DragonsUtils],
    authors="Lucas Valenzuela",
    sitename="DragonsUtils.jl",
    format=Documenter.HTML(;
        canonical="https://juliacosmosims.gitlab.io/DragonsUtils.jl",
        edit_link="main",
        assets=String[],
    ),
    pages=[
        "Home" => "index.md",
    ],
)
