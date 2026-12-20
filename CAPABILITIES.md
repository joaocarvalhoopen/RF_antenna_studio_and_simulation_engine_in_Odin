# Capability and evidence matrix

Run `make regen_reports` to populate the generated data links. [The archive guide](reports/README.md) identifies which records retain their original numerical methods and execution context.

Snapshot for RF Studio 0.3.0, 2026-12-19, Linux amd64. Scope follows the supplied engineering plan. The state applies to the listed observable and geometry at the listed samples. No row has the state **experimentally validated**. No continuous operating band or production accuracy specification has been established.

- **Planned** means the path is absent or has no useful implementation yet.
- **Implemented** means there is runnable code, with insufficient evidence for the requested physical claim.
- **Numerically verified** means the specified analytical, algebraic or convergence control was run.
- **Compared with independent reference** records a comparison and its limitations. The discrepancy column determines what can be inferred.

The [material studies](reports/materials/README.md) and [polarization gallery](reports/polarization/README.md) supplement the [0.2 sensitivity audit](reports/refinement/README.md). Historical 0.1 outputs remain available. [Current checks](reports/qualification/v03/README.md) and [the editor gallery](reports/studio/README.md) are separate from physical evidence.

## Analytical and numerical foundations

| ID | Method and quantity | Geometry, port and frequency | State | Test or limitation |
|---|---|---|---|---|
| T00 | SI units, types, phase and basis vectors | Vacuum quarter wavelength, 300 MHz | Numerically verified | [Base tests](src/base/base_test.odin), phase error below 1e-14 |
| T01 | Pivoted complex LU and multiple RHS | Manufactured small systems | Numerically verified | Backward error <= 1e-11, row swaps, zero RHS and singular rejection |
| T01 | Gauss-Legendre and angular rules | Unit polynomial controls | Numerically verified | Orders 1 through 32, powers through 2n-1, absolute error below 1e-12 |
| M2 | Self and mutual Green integrals | 10 mm segments, radius 0.2 mm, k = 6.3 rad/m | Numerically verified | Independent 2D integral, order 64, error below 1e-11 relative to scalar integral |
| T02 | Hertzian D, polar nulls | Prescribed ideal element, scale independent | Numerically verified | [1.500000 linear](reports/hertzian/report.md), target abs error < 1e-5 |
| T03 | Half-wave D and width | Prescribed sinusoid, scale independent | Compared with independent reference | [2.150880 dBi and 78.077719 deg](reports/halfwave/report.md), within 0.01 dB and 0.5 deg |
| T04 | Peak power waves | 50 ohm reference, ideal matched, 100 ohm, reactive, open and short loads | Numerically verified | Gamma 1/3, VSWR 2, -9.542425 dB and acceptance 8/9 for 100 ohm |
| T14 | Dense and Yee estimates | Section 3 dimensions | Numerically verified | Overflow, index and cap rejection. 100000 unknowns refused before allocation |
| T14 | Point-level cancellation and restart | Five-point T05 batch | Numerically verified | Incompatible resume rejected. Resumed port CSV identical to continuous run |

## Wires, networks and design

| ID | Method and quantity | Geometry, port and frequency | State | Test or limitation |
|---|---|---|---|---|
| T05 | Reduced EFIE, current, Zin, S11, D and power | 0.499654096667 m PEC dipole, radius 0.2 mm, ideal 1 V centre feed, 50 ohm. 270, 285, 300, 315, 330 MHz | Numerically verified | [Three meshes and doubled quadrature](reports/dipole/report.md). Worst last-pair relative Z 0.005689, absolute S11 0.002801, D 0.000483 dB. Maximum relative balance below 4e-7 |
| M3 | Reduced EFIE input Z | Unloaded NEC-2 Example 1, 299.8 MHz | Compared with independent reference | [Printed example](references/README.md), 3.08% complex Z difference at 32 segments. Different feed and discretization |
| T06 | PEC S11 and D scale | 1 GHz baseline, 30, 300, 915 MHz, 2.45, 5.8, 24, 77, 140, 220, 250 GHz | Numerically verified | [Scaled cases](reports/qualification/reference.log) within 1e-6 absolute S and 0.001 dB D. Real materials excluded |
| M4 | Ideal PEC image | Normal monopole, 300 MHz, grounded node 0 | Numerically verified | Half the dipole Z and twice its linear D |
| M4 | Series load and junction transfer currents | [Square loop](cases/loop.json), 20 ohm load, 300 MHz | Numerically verified | Endpoint continuity and power balance only. [Impedance trend failed](reports/loop_fine/report.md), including without the load |
| M4 | Circumferential kernel and distributed source | [Fixed-width loop](reports/refinement/loop_distributed/report.md), 300 MHz, width 15.625 mm | Numerically verified | Last relative Z change 0.000161, S change 5.94e-5. Independent static self integral and finite load identity tested. Point-source convergence remains open |
| M4 | Two-arm Archimedean wire spiral | [Fixed polygon](reports/refinement/spiral/report.md), 2.2, 2.45 and 2.7 GHz | Numerically verified | Three current meshes, mirrored handedness and zero free ends. Separate [polygon study](reports/refinement/README.md) through 144 chords |
| M4 | Bifilar helix | [Rising arms](reports/studio/helix/solution/report.md) at three frequencies | Implemented | Positive power and balance, no converged independent reference |
| M9 | Spiral geometry search | 100 ohm drive at 2.45 GHz | Numerically verified | [Selected candidate](reports/spiral_design/design.md) and [120-chord repeat](reports/refinement/design_120/report.md) with S11 -11.77 dB. No broadband match claim |
| M4 | Multiwire patterns | [Three-element Yagi](reports/yagi/view.md), 300 MHz | Implemented | Positive power and numerical balance checked. Mesh convergence and measured pattern pending |
| T13 | S, Z, Y and matched pattern | [Two dipoles](cases/coupled.json), 50 ohm, 285, 300, 315 MHz | Numerically verified | Reciprocity, full passivity eigenvalue, mirror and permutation at all three frequencies. [Mesh study](reports/coupled_study/report.md) passed. No array calibration |
| M4 | Internal impedance and power loss | [Copper dipole](reports/materials/dipole_copper/report.md), [spiral](reports/materials/spiral/solution/report.md) | Numerically verified | DC and high-frequency limits, custom conductivity equivalence, power closure, three meshes and quadrature repeat. Smooth round conductors only |
| M4 | Polarized two-port drive and receive projections | [Crossed copper dipoles](reports/polarization/README.md), 300 MHz, +z with phi = 0 | Numerically verified | Six drives, matched network invariance, power-wave reconstruction and analyzer projection. Direction-specific response |
| M4 | Legacy Touchstone | One or two ports, Hz S RI, common real reference | Numerically verified | Round trip and [asymmetric fixture](references/order.s2p). External instrument file and Touchstone 2 keywords pending |
| M4 | Adaptive sampling, zero reactance, minimum and -10 dB edges | 64-segment fixed dipole, 270 to 330 MHz | Numerically verified | [29 midpoint checks](reports/sweep/band.md) and additional independent frequencies in the tests. Narrow missed resonances remain possible |
| M4 | Complex exterior E and H | T05 dipole with [probe](reports/probe/fields.csv), 300 MHz far-limit check | Numerically verified | Far-limit E and H within 1e-5. No sub-radius or on-surface model |
| M4 | Charge, gain, realized gain and matched effective area | Wire solutions, selected RF points | Implemented | Derived from current, power and gain. Independent reception and charge data pending |
| M9 | Local length search and tolerance samples | Unloaded T05 dipole at 300 MHz | Numerically verified | [Candidate](reports/design/design.md) checked on doubled mesh and other sweep points. Seed 285. No claim of global optimality |

## Static, surface and time-domain models

| ID | Method and quantity | Geometry, port and frequency | State | Test or limitation |
|---|---|---|---|---|
| T07 | Finite-volume R and C, integral external L | [Uniform bar and ideal coax](reports/static/report.md), 0 Hz | Numerically verified | Largest 128-cell relative error 1.55e-5. Explicit return, no fringing |
| M5 | Scaled loop and charge decomposition | Side 0.25 m, radius 0.5 mm square, 1 Hz to 1 MHz by decades | Numerically verified | Same-kernel static L and ordinary EFIE overlap. Lowest tested positive point 1 Hz for L only |
| M5 | General graph decomposition | [Two loops sharing a branch](reports/low_loops/report.md), 1 Hz to 1 MHz | Numerically verified | One- and two-cycle tests and 1 MHz full EFIE comparison. Inductance only at the lowest frequencies |
| M6 | Triangles, orientation, RWG and ASCII STL | [Two-face plate](reports/plate/report.md), 1 GHz plane wave | Implemented | Unit conversion, shared edges and boundary counts tested. One-basis RCS is a smoke case |
| T08 | RWG CFIE co-polar backscatter | PEC sphere, +z wave, x polarization, 18 ratios a/lambda from 0.1 to 0.8 | Numerically verified | [Independent Odin Mie series](reports/sphere/report.md). Relative L2 1.020% at 1920 unknowns. Peak sampled at 0.16364 |
| M6, M8 | Ring-fed tube, reduced wire and Yee edge | [Half-wave element](reports/compare/report.md), 300 MHz | Implemented | Refined wire and tube differ by about 0.52 ohm. Yee reactance differs by about 21 ohm. Port and radius mismatch unresolved |
| T09 | Vacuum wave, PEC, dielectric and CPML | 1 GHz normal incidence, 80 cells/wavelength | Numerically verified | Complex reflection errors below 0.01, boundary below -40 dB for 12, 18 and 24 cells |
| M7 | Oblique absorption and cavity | TMz modal tests at 0, 30 and 45 degrees. Unit-side PEC cavity | Numerically verified | [Optimized log](reports/qualification/optimized.log), worst modal boundary below -71 dB, maximum cavity error 0.000433 at 32 cells |
| M7 | Time-domain dispersion | Passive Debye line, 1 GHz, auxiliary polarization check at 10 GHz | Numerically verified | Shifted reflection error below 0.01. No fitted 3D dispersive medium |
| M7 | 3D face, edge and corner CPML memory | 24 cubed grid, six cells per boundary, localized pulse | Numerically verified | Late source field below 1% of peak with zero net injected charge. Quantitative broadband 3D boundary map pending |
| M7 | Radix-two FFT | Synthetic real sinusoid in a complex array | Numerically verified | Forward spectrum and inverse errors below 1e-12 |
| M6 | Conducting surface impedance and polarized plane wave | [Copper plate](reports/materials/plate/report.md), 1 GHz | Implemented | Smoke calculation on two triangles. No converged metal reference |
| M7 | Smooth surface admittance | Copper at 1, 2.45, 10 and 250 GHz | Numerically verified | Impedance within 0.3% at 200 steps per period. At 1 GHz relative error in 1 + Gamma below 1% in 1D |
| M7 | [Finite sheets and substrates](MATERIALS.md) | [Three patch runs and aluminum horn](reports/materials/README.md) | Implemented | Single meshes, equivalent conductivity at one reference, horn risers and outer faces remain PEC. Mesh and measurement studies needed |
| T10 | Modal 3D Yee transmission | [WR3.4-sized PEC guide](reports/guide/report.md), 220, 235, 250 GHz | Numerically verified | Finest abs(S11) below 0.0007, maximum amplitude error 1.12e-5 and phase error 0.327 deg |
| T11 | Conductive substrate, fixed-area port and Huygens box | [Patch](reports/refinement/patch_fine/report.md), 1 to 3 GHz | Compared with independent reference | Fine minimum 2.418 GHz versus 2.406 GHz label, peak 6.751 dBi at the monitor. Provisional plotting targets met. Local complex RMS versus baseline 0.161. No independent complex RMS |
| T11 | Mur and CPML comparison | Same patch, 25 ns | Implemented | [Mur control](reports/refinement/patch_mur/report.md) shows apparent radiation to acceptance ratio 1.017. Boundary sensitivity, no acceptance claim |
| T11, T12 | Surface current | Top patch sheet and inner axial horn walls | Implemented | Sheet sign, jump and normalization tests. [Patch](reports/studio/patch/currents/studio.jpeg) and [horn](reports/studio/horn/currents/studio.jpeg) current distributions lack independent measured current data |
| T12 | Discrete TE10 and two planes | [Horn](reports/refinement/horn_28/report.md), 220, 235, 250 GHz | Compared with independent reference | At 28 cells, return losses 28.51, 31.49, 31.05 dB. Last 250 GHz mesh change 2.18 dB. One 16-cell point misses the published bound. No continuous band claim |
| T12 | Exterior Huygens surface and PEC flange image | [20-cell horn](reports/refinement/horn_exterior112/report.md) | Numerically verified | Angular power integral stable from 84 to 112 nodes, octant symmetry control passed. This checks integration only. Exterior pattern differs from aperture-only estimate |

## Execution, visualization and remaining coverage

| Method | Scope | State | Evidence or next work |
|---|---|---|---|
| Parallel assembly, blocked LU and AVX2 matvec | 511 unknowns, 1 to 24 workers | Numerically verified | [Native benchmark](reports/qualification/v03/bench.txt). Vector matvec was faster in this build. The original scalar path remains the baseline |
| Parallel Yee, monitoring and buffered output | 48 cubed field test, 5400 monitor panels | Numerically verified | Serial and four-worker fields agree exactly with sheet histories. Performance is case-specific |
| Restarted GMRES and full-pivot cross approximation | 127 unknowns on a straight wire | Numerically verified | 11917 stored complex entries versus 16129 dense, 60 iterations. Original dense operator retained |
| CPU rasterizer, JPEG, PNG and SVG | Meshes, currents, radiation and Studio frames | Implemented | [Independent decoding and format switching](reports/qualification/v03/formats.log). JPEG is lossy. Field data stay numerical |
| Automatic CPU allocation | Process affinity up to 24 workers | Numerically verified | [Three repetitions per count](reports/qualification/v03/spiral.csv). Eight compared wire CSVs unchanged across 1, 8 and 24 workers |
| [RF Studio](STUDIO.md) | Linux amd64, editable geometry, camera, ports, network and polarization views | Implemented | Headless image and control tests, handle dragging, asynchronous solving, undo, redo, save, reopen and protocol replay passed. Live display connection returned EPERM |
| Physical slots, calibrated coaxial launches, mixed wire/surface junctions | General antennas | Planned | Require new formulations and independent tests |
| Arbitrary 3D scenes, anisotropic material tensors, nonuniform grids and calibrated ports | General FDTD | Planned | One isotropic board layer and named metals are supported today |
| Measured validation and release qualification | Every capability | Planned | Requires independent review, calibrated data, uncertainty and versioned coverage |
| FEM, layered Green functions, Floquet boundaries, physical optics, multipole acceleration | Extended regimes | Planned | Each requires a separate target problem and evidence plan |

Additional polarimetric, MIMO, exposure, thermal and industrial CAD workflows are outside the demonstrated scope. See [the implementation manual](HOW_ALL_IT_WORKS.md) for formulas and [the development record](PROGRESS.md) for exact commands.
