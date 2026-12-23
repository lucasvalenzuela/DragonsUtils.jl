module DragonsUtils

using CosmoParticleUtils
using CosmoParticles
using CosmoParticles: AbstractParticles, AbstractParticleCollection
using CosmoReaderBase
using CosmoReaderBase: AbstractSimulationParticleCollection
using Cosmology
using InvertedIndices: Not
using CosmoSimsUtils: a2lookback
using Unitful

export prepare_subhalo!, apply_prepare_params!, set_age_and_met!

"""
    prepare_subhalo!(subhalo::Subhalo, rvir; rinit=4, rlimit=1) -> subhalo, params::NamedTuple

Prepare the subhalo by shifting it to its center of mass and velocity.

Returns the subhalo and the parameters as a tuple.

# Example
```julia
subhalo::Subhalo
halo = get_halo(subhalo)
rvir = read_prop(halo, :rvir)
typeprops = [:stars => [:id, :pos, :vel, :mass]] # minimal properties needed
read_particles!(subhalo, typeprops, rvir; shift_to_center=true)

subhalo, params = prepare_subhalo!(subhalo, rvir)

params isa NamedTuple
params.mstar # stellar mass
params.rhalf # half-mass radius
params.r0 # center of mass offset (i.e., the subhalo had to be shifted by -r0)
params.v0 # center of velocity offset (i.e., the subhalo's velocity had to be shifted by -v0), or `nothing` if no velocities are available

# shift the halo or other particles/particle collections by the same offsets
apply_prepare_params!(halo, params)
```

# Returned NamedTuple
- `mstar`
- `rhalf`
- `r0`
- `v0`

See also [`apply_prepare_params!`](@ref).
"""
function prepare_subhalo!(
    s::Subhalo,
    rvir;
    rinit=4,
    rlimit=1,
    rvel=1,
    posprop=:pos,
    velprop=:vel,
    massprop=:mass,
)
    r = 0.1rvir
    s, r0 = _shift!(s, r; rinit, rlimit, posprop, massprop)
    rhalf = half_mass_radius(s.stars; rmax=r, posprop, massprop)
    s, v0 = _shift_vel!(s, rvel * rhalf; posprop, velprop, massprop)
    mstar = sumprop(filter(s.stars, CosmoSphere(r)), massprop)
    params = (; mstar, rhalf, r0, v0)
    return s, params
end

function _shift!(s::Subhalo, rmax; rinit=4, rlimit=1, posprop=:pos, massprop=:mass)
    rhalf = half_mass_radius(s.stars; rmax, posprop, massprop)
    r0 = center_of_mass_iterative(s.stars, rinit * rhalf; limit_radius=rlimit * rhalf, posprop, massprop)
    translate!(s, -r0, posprop)
    return s, r0
end

function _shift_vel!(s::Subhalo, rmax; posprop=:pos, velprop=:vel, massprop=:mass)
    haskey(s.stars, velprop) || return s, nothing
    v0 = center_of_velocity(s.stars, rmax; posprop, velprop, massprop)
    translate!(s, -v0, velprop)
    return s, v0
end

"""
    apply_prepare_params!(p::Union{AbstractParticles,AbstractParticleCollection}, params; posprop=:pos, velprop=:vel)

Shift the particles `p` by the position and velocity offsets saved in the parameters.

# Example
```julia
subhalo::Subhalo
halo = get_halo(subhalo)
rvir = read_prop(halo, :rvir)
typeprops = [:stars => [:a_form, :zs, :iM]] # minimal properties needed
read_particles!(subhalo, typeprops, rvir; shift_to_center=true)

subhalo, params = prepare_subhalo!(subhalo, rvir)

# shift the halo or other particles/particle collections by the same offsets
apply_prepare_params!(halo, params)
```
See also [`prepare_subhalo!`](@ref).
"""
function apply_prepare_params!(
    p::Union{AbstractParticles,AbstractParticleCollection},
    params;
    posprop=:pos,
    velprop=:vel,
)
    translate!(p, -params.r0, posprop)
    !isnothing(params.v0) && translate!(p, -params.v0, velprop)
    return p
end

# The metal mass fractions from the masses `zs` of the elements in the output of OpenGadget3, which do not include
# hydrogen. `ignore` are the rows that are not metals: helium and the rows that are not elements.
function _metallicity(zs::AbstractMatrix, mass_init::AbstractVector; ignore=[:He, :Ia, :II, :AB])
    axes(zs, 2) == axes(mass_init, 1) || throw(
        DimensionMismatch(
            "zs and mass_init must have the same particles, got $(axes(zs, 2)) and $(axes(mass_init, 1))",
        ),
    )
    metals = @view zs[Not(ignore), :]
    return [sum(@view metals[:, i]) / mass_init[i] for i in axes(zs, 2)]
end

"""
    set_age_and_met!(pc::AbstractSimulationParticleCollection)

Sets the ages and metallicities of the stellar particles contained in `pc` as needed from the outputs of OpenGadget.

The age is determined from the scale factor at which the stellar particles were formed.
The metallicity (mass fraction of metals over total mass) is determined from the metallicity `Zs` property.

# Example
```julia
halo::Halo
rvir = read_prop(halo, :rvir)
typeprops = [:stars => [:a_form, :Zs, :iM]] # minimal properties needed
read_particles!(halo, typeprops, rvir)

set_age_and_met!(halo)

subhalo.stars.age # in Gyr
subhalo.stars.met # as mass fractions
```

# Keyword arguments
- `doage=true`: whether to compute and set the ages
- `domet=true`: whether to compute and set the metallicities
- `ptype=:stars`
- `a_form_prop=:a_form`
- `zsprop=:Zs`
- `ageprop=:age`
- `metprop=:met`
- `minitprop=:iM`
"""
function set_age_and_met!(
    p::AbstractSimulationParticleCollection;
    doage=true,
    domet=true,
    ptype=:stars,
    a_form_prop=:a_form,
    zsprop=:Zs,
    ageprop=:age,
    metprop=:met,
    minitprop=:iM,
)
    snapshot = get_snapshot(p)
    c = cosmology(snapshot)
    z = redshift(snapshot)
    if doage
        p[ptype][ageprop] = a2lookback(p[ptype][a_form_prop], c, z) # in Gyr
    end
    if domet
        p[ptype][metprop] = _metallicity(p[ptype][zsprop], p[ptype][minitprop])
    end

    return p
end


end # module
