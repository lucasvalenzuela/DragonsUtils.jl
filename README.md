# DragonsUtils

[![Dev](https://img.shields.io/badge/docs-dev-blue.svg)](https://juliacosmosims.gitlab.io/DragonsUtils.jl/dev)
[![Build Status](https://github.com/juliacosmosims/DragonsUtils.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/juliacosmosims/DragonsUtils.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Build Status](https://gitlab.com/juliacosmosims/DragonsUtils.jl/badges/main/pipeline.svg)](https://gitlab.com/juliacosmosims/DragonsUtils.jl/pipelines)
[![Coverage](https://gitlab.com/juliacosmosims/DragonsUtils.jl/badges/main/coverage.svg)](https://gitlab.com/juliacosmosims/DragonsUtils.jl/commits/main)

## Installation

This package is available through the public registry
[CosmoAnalysisRegistry](https://github.com/lucasvalenzuela/CosmoAnalysisRegistry). Add the registry
once per Julia installation, together with the General registry, which provides the dependencies:
```julia
using Pkg
Pkg.Registry.add("General")
Pkg.Registry.add(url="https://github.com/lucasvalenzuela/CosmoAnalysisRegistry")
```

The package requires Julia 1.12 or newer and can then be installed with:
```julia
Pkg.add("DragonsUtils")
```
