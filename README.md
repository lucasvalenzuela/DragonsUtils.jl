# DragonsUtils

[![Stable](https://img.shields.io/badge/docs-stable-blue.svg)](https://lucasvalenzuela.github.io/DragonsUtils.jl/stable/)
[![Dev](https://img.shields.io/badge/docs-dev-blue.svg)](https://lucasvalenzuela.github.io/DragonsUtils.jl/dev/)
[![Build Status](https://github.com/lucasvalenzuela/DragonsUtils.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/lucasvalenzuela/DragonsUtils.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Coverage](https://codecov.io/gh/lucasvalenzuela/DragonsUtils.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/lucasvalenzuela/DragonsUtils.jl)
[![Aqua](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)

DragonsUtils is a Julia package that prepares the particles of simulated galaxies for the analysis: it shifts subhalos
to the center of mass and velocity of their stars, and computes the ages and metallicities of the stars from the output
of OpenGadget3.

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

## Usage

The functions work with the subhalos of a reader built on
[CosmoReaderBase](https://github.com/lucasvalenzuela/CosmoReaderBase.jl), e.g., GadgetReader:

```julia
using DragonsUtils, GadgetReader

sim = GadgetSimulation("path/to/simulation")
subhalo = Subhalo(get_last_snapshot(sim), 0)
halo = get_halo(subhalo)
rvir = read_prop(halo, :rvir)

typeprops = [:stars => [:pos, :vel, :mass, :a_form, :iM, :Zs], :gas => [:pos, :vel, :mass]]
read_particles!(subhalo, typeprops, rvir; shift_to_center=true)

# shift all particles to the center of mass and velocity of the stars
subhalo, params = prepare_subhalo!(subhalo, rvir)
params.mstar  # stellar mass within 0.1rvir
params.rhalf  # half-mass radius of these stars

set_age_and_met!(subhalo)
subhalo.stars.age  # in Gyr
subhalo.stars.met  # as mass fractions
```
