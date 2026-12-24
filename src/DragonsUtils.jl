module DragonsUtils

using CosmoParticleUtils
using CosmoParticles
using CosmoReaderBase
using CosmoReaderBase: AbstractSimulationParticleCollection
using InvertedIndices: Not

export prepare_subhalo!, apply_prepare_params!, set_age_and_met!

"""
    prepare_subhalo!(subhalo::Subhalo, rvir; kwargs...) -> subhalo, params

Shifts the particles of the subhalo to the center of mass and velocity of its stars.

The particles have to be read with `shift_to_center=true`, and the stars with their positions and masses. `rvir` is the
virial radius of the halo; stars within `0.1rvir` count as the galaxy. The velocities are only shifted if the stars have
them.

Returns the subhalo and a `NamedTuple` `params` with the fields
- `mstar`: stellar mass within `0.1rvir`
- `rhalf`: half-mass radius of the stars within `0.1rvir`
- `r0`: center of mass, by which the positions were shifted
- `v0`: center of velocity, by which the velocities were shifted, or `nothing` without velocities

[`apply_prepare_params!`](@ref) shifts other particles by the same offsets.

# Keyword arguments
- `rinit=4`: radius of the starting sphere of
  [`center_of_mass_iterative`](@extref CosmoParticleUtils.center_of_mass_iterative) in half-mass radii
- `rlimit=1`: smallest radius of its spheres in half-mass radii
- `rvel=1`: radius in half-mass radii within which the
  [`center_of_velocity`](@extref CosmoParticleUtils.center_of_velocity) is determined
- `posprop::Symbol=:pos`, `velprop::Symbol=:vel`, and `massprop::Symbol=:mass`: the properties with the positions,
  velocities, and masses

# Examples
```jldoctest
julia> subhalo = Subhalo(get_last_snapshot(sim), 1);

julia> subhalo.stars = Particles(
           :stars,
           :pos => [1.0 3.0 2.0 2.0; 1.0 1.0 0.0 2.0; 0.0 0.0 0.0 0.0],
           :mass => [1e9, 1e9, 1e9, 1e9],
       );

julia> subhalo, params = prepare_subhalo!(subhalo, 100.0);

julia> params
(mstar = 4.0e9, rhalf = 1.0, r0 = [2.0, 1.0, 0.0], v0 = nothing)

julia> subhalo.stars.pos
3×4 Matrix{Float64}:
 -1.0  1.0   0.0  0.0
  0.0  0.0  -1.0  1.0
  0.0  0.0   0.0  0.0
```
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
    mstar = sumprop(filter(s.stars, CosmoSphere(r), posprop), massprop)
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
    v0 = center_of_velocity(s.stars; rmax, posprop, velprop, massprop)
    translate!(s, -v0, velprop)
    return s, v0
end

"""
    apply_prepare_params!(p::AbstractParticles, params; posprop=:pos, velprop=:vel) -> p
    apply_prepare_params!(pc::AbstractParticleCollection, params; posprop=:pos, velprop=:vel) -> pc

Shifts the particles by the position and velocity offsets `params.r0` and `params.v0` of [`prepare_subhalo!`](@ref),
e.g., those of the halo of the subhalo or further particles of the subhalo.

The particles have to be relative to the same center as those of the subhalo before it was prepared.

# Examples
```jldoctest
julia> gas = Particles(:gas, :pos => [2.0 5.0; 1.0 1.0; 0.0 0.0], :vel => [10.0 20.0; 0.0 0.0; 0.0 0.0]);

julia> apply_prepare_params!(gas, (; r0=[2.0, 1.0, 0.0], v0=[10.0, 0.0, 0.0]));

julia> gas.pos
3×2 Matrix{Float64}:
 0.0  3.0
 0.0  0.0
 0.0  0.0

julia> gas.vel
3×2 Matrix{Float64}:
 0.0  10.0
 0.0   0.0
 0.0   0.0
```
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
    set_age_and_met!(pc::AbstractSimulationParticleCollection; kwargs...) -> pc

Adds the ages and metallicities of the stars to the particles, which are read from the output of OpenGadget3.

The ages are those of [`add_stellar_ages!`](@extref CosmoParticleUtils.add_stellar_ages!), in Gyr at the snapshot, and
need the formation scale factors of the stars. The metallicities are mass fractions, and need the masses of the elements
and the initial masses of the stars. Particles without stars are left unchanged.

# Keyword arguments
- `doage=true`: whether to add the ages
- `domet=true`: whether to add the metallicities
- `future::Symbol=:negative`: how stars that form after the snapshot are treated; by default, their ages are negative
  (see [`stellar_ages`](@extref CosmoParticleUtils.stellar_ages))
- `ptype::Symbol=:stars`: the particle type of the stars
- `a_form_prop::Symbol=:a_form`: the property with the formation scale factors
- `zsprop::Symbol=:Zs`: the property with the masses of the elements, a matrix with the names of the elements as row names
- `minitprop::Symbol=:iM`: the property with the initial masses
- `ageprop::Symbol=:age` and `metprop::Symbol=:met`: the properties that the ages and metallicities are stored as

# Examples
```jldoctest
julia> halo = Halo(get_last_snapshot(sim), 1);

julia> halo.stars = Particles(
           :stars,
           :a_form => [0.25, 0.5],
           :iM => [1e6, 1e6],
           :Zs => NamedRowArray([3e5 3e5; 1e4 2e4; 2e3 4e3], [:He, :O, :Fe]),
       );

julia> set_age_and_met!(halo);

julia> halo.stars.met
2-element Vector{Float64}:
 0.012
 0.024

julia> halo.stars.age == stellar_ages([0.25, 0.5], get_last_snapshot(sim))
true
```
"""
function set_age_and_met!(
    pc::AbstractSimulationParticleCollection;
    doage=true,
    domet=true,
    future::Symbol=:negative,
    ptype=:stars,
    a_form_prop=:a_form,
    zsprop=:Zs,
    ageprop=:age,
    metprop=:met,
    minitprop=:iM,
)
    doage && add_stellar_ages!(pc; ptype, aprop=a_form_prop, ageprop, future)
    if domet && haskey(pc, ptype)
        stars = pc[ptype]
        stars[metprop] = _metallicity(stars[zsprop], stars[minitprop])
    end
    return pc
end

end # module
