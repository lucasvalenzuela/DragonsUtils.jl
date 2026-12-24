using DragonsUtils
using Aqua
using ExplicitImports
using JET
using Test

using CosmoParticles
using CosmoParticleUtils
using CosmoReaderBase
using NamedRowArrays
using Random
using Unitful
using UnitfulAstro

# mock simulation of the test suite of CosmoReaderBase
include(joinpath(pkgdir(CosmoReaderBase), "test", "mocksims.jl"))
using .MockSims: mocksim

const R0 = [0.5, 0.2, -0.3]
const V0 = [30.0, -20.0, 10.0]

# Subhalo with stars around R0 that move with V0, a satellite outside of 10 kpc, and gas at the position R0
function mock_subhalo(; T=Float64, unitful=false, posprop=:pos, velprop=:vel, massprop=:mass)
    rng = Xoshiro(1)
    n = 5000
    direction = randn(rng, 3, n)
    direction ./= colnorm(direction)'
    pos = [direction .* 5 .* rand(rng, n)' .^ 2 .+ R0;; randn(rng, 3, 500) .+ [20, 0, 0]]
    vel = [10 .* randn(rng, 3, n) .+ V0;; randn(rng, 3, 500) .+ 300]
    mass = 1e5 .* (1 .+ rand(rng, n + 500))
    len, speed, m = unitful ? (u"kpc", u"km/s", u"Msun") : (1, 1, 1)

    subhalo = Subhalo(get_snapshot(mocksim(), 2), 1)
    subhalo.stars =
        Particles(:stars, posprop => T.(pos) * len, velprop => T.(vel) * speed, massprop => T.(mass) * m)
    subhalo.gas = Particles(:gas, posprop => T.([R0;;]) * len, velprop => T.([V0;;]) * speed)
    return subhalo
end

mock_stars(a_form; m=1) = Particles(
    :stars,
    :a_form => a_form,
    :iM => [1e6, 2e6, 4e6] * m,
    :Zs => NamedRowArray(
        [3e5 6e5 1e6; 1e4 2e4 0; 2e3 4e3 0; 5e3 5e3 5e3; 7e3 7e3 7e3; 1 1 1] * m,
        [:He, :O, :Fe, :Ia, :II, :AB],
    ),
)

@testset "DragonsUtils.jl" begin
    @testset "Code quality" begin
        Aqua.test_all(DragonsUtils)
        @test check_no_stale_explicit_imports(DragonsUtils) === nothing
        @test check_no_self_qualified_accesses(DragonsUtils) === nothing
        if JET.JET_AVAILABLE
            JET.test_package(DragonsUtils; target_modules=(DragonsUtils,))
        end
    end

    @testset "Preparing subhalos, T=$T, unitful=$unitful" for T in (Float32, Float64),
        unitful in (false, true)

        len, speed, m = unitful ? (u"kpc", u"km/s", u"Msun") : (1, 1, 1)
        rvir = 100 * len
        subhalo = mock_subhalo(; T, unitful)
        original = mock_subhalo(; T, unitful)
        prepared, params = prepare_subhalo!(subhalo, rvir)
        @test prepared === subhalo
        @test keys(params) == (:mstar, :rhalf, :r0, :v0)
        @test eltype(params.r0 / len) == T

        # the center of the galaxy without the satellite
        @test params.r0 / len ≈ R0 atol = 0.05
        @test params.v0 / speed ≈ V0 atol = 1.5
        # all particle types are shifted
        for type in (:stars, :gas)
            @test subhalo[type].pos ≈ original[type].pos .- params.r0
            @test subhalo[type].vel ≈ original[type].vel .- params.v0
        end

        inside = colnorm(subhalo.stars.pos) .≤ 10 * len
        @test 5000 ≤ count(inside) < 5010
        @test params.mstar ≈ sum(subhalo.stars.mass[inside])
        @test params.rhalf ≈ half_mass_radius(subhalo.stars.pos[:, inside], subhalo.stars.mass[inside])
        # r = 5x² for a uniform x
        @test params.rhalf / len ≈ 1.25 rtol = 0.05

        # further particles of the same subhalo
        @test apply_prepare_params!(original, params) === original
        @test original.stars.pos == subhalo.stars.pos
        @test original.stars.vel == subhalo.stars.vel
    end

    @testset "Keyword arguments of prepare_subhalo!" begin
        params = prepare_subhalo!(mock_subhalo(), 100.0)[2]
        names = (; posprop=:x, velprop=:v, massprop=:m)
        subhalo, renamed = prepare_subhalo!(mock_subhalo(; names...), 100.0; names...)
        @test renamed == params
        other = mock_subhalo(; names...)
        apply_prepare_params!(other, renamed; posprop=:x, velprop=:v)
        @test other.stars.x == subhalo.stars.x
        @test other.stars.v == subhalo.stars.v

        # the centers are those of CosmoParticleUtils for the given radii
        stars = mock_subhalo().stars
        rhalf = half_mass_radius(stars; rmax=10.0)
        subhalo, params = prepare_subhalo!(mock_subhalo(), 100.0; rinit=3, rlimit=0.5, rvel=2)
        @test params.r0 == center_of_mass_iterative(stars, 3rhalf; limit_radius=0.5rhalf)
        shifted = translate(stars, -params.r0)
        @test params.v0 ≈ center_of_velocity(shifted; rmax=2 * params.rhalf)
        @test params.v0 != prepare_subhalo!(mock_subhalo(), 100.0; rinit=3, rlimit=0.5)[2].v0
    end

    @testset "Subhalos without velocities or stars" begin
        subhalo = mock_subhalo()
        delete!(subhalo.stars, :vel)
        gasvel = copy(subhalo.gas.vel)
        subhalo, params = prepare_subhalo!(subhalo, 100.0)
        @test isnothing(params.v0)
        @test subhalo.gas.vel == gasvel
        p = Particles(:gas, :pos => zeros(3, 2), :vel => ones(3, 2))
        apply_prepare_params!(p, params)
        @test p.pos == [-params.r0;; -params.r0]
        @test p.vel == ones(3, 2)

        @test_throws "no particles within rmax" prepare_subhalo!(mock_subhalo(), 0.001)
    end

    @testset "Ages and metallicities" begin
        snapshot = get_snapshot(mocksim(), 2)
        # the last star forms after the snapshot
        a_form = [0.4, 0.8, 1.2] ./ (1 + redshift(snapshot))
        # helium, the rows of the supernovae, and the row of the AGB stars are not metals
        met = [0.012, 0.012, 0.0]
        halo = Halo(snapshot, 1)
        halo.stars = mock_stars(a_form)
        @test set_age_and_met!(halo) === halo
        @test halo.stars.age == stellar_ages(a_form, snapshot)
        @test halo.stars.age[3] < 0
        @test halo.stars.met ≈ met

        # with units, the ages have units, but not the metallicities
        pc = SimulationParticleCollection(snapshot, mock_stars(a_form; m=1u"Msun"))
        CosmoReaderBase.record_units!(pc, :physical, true)
        set_age_and_met!(pc; future=:zero)
        @test pc.stars.age == stellar_ages(a_form, snapshot; unitful=true, future=:zero)
        @test pc.stars.met ≈ met
        @test eltype(pc.stars.met) == Float64

        # only one of the two, for which the other properties are not needed
        halo.stars = mock_stars(a_form)
        delete!(halo.stars, :a_form)
        set_age_and_met!(halo; doage=false)
        @test halo.stars.met ≈ met
        @test !haskey(halo.stars, :age)
        halo.stars = Particles(:stars, :a_form => a_form)
        set_age_and_met!(halo; domet=false)
        @test collect(keys(halo.stars)) == [:a_form, :age]

        # other names
        stars = mock_stars(a_form)
        halo.new = Particles(:new, :a => a_form, :m => stars.iM, :z => stars.Zs)
        set_age_and_met!(
            halo;
            ptype=:new,
            a_form_prop=:a,
            minitprop=:m,
            zsprop=:z,
            ageprop=:t,
            metprop=:fraction,
        )
        @test halo.new.t == stellar_ages(a_form, snapshot)
        @test halo.new.fraction ≈ met

        # the type of the values
        stars = mock_stars(Float32.(a_form))
        halo.stars = Particles(
            :stars,
            :a_form => stars.a_form,
            :iM => Float32.(stars.iM),
            :Zs => NamedRowArray(Float32.(collect(stars.Zs)), [:He, :O, :Fe, :Ia, :II, :AB]),
        )
        set_age_and_met!(halo)
        @test eltype(halo.stars.age) == eltype(halo.stars.met) == Float32
        @test halo.stars.met ≈ met

        # particles without stars
        halo = Halo(snapshot, 1)
        halo.dm = Particles(:dm, :mass => ones(3))
        set_age_and_met!(halo; ptype=:gas)
        @test collect(keys(halo)) == [:dm]
        @test collect(keys(halo.dm)) == [:mass]
        @test_throws "no particle type :star, only" set_age_and_met!(halo; ptype=:star)
    end
end
