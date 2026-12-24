```@meta
CurrentModule = DragonsUtils
```

# DragonsUtils

[DragonsUtils](https://github.com/lucasvalenzuela/DragonsUtils.jl) prepares the particles of simulated galaxies for the
analysis: it shifts subhalos to the center of mass and velocity of their stars, and computes the ages and metallicities
of the stars from the output of OpenGadget3.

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

## Reference

```@autodocs
Modules = [DragonsUtils]
```
