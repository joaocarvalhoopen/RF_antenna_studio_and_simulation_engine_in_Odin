# Development log

The current state is [RF Studio 0.3](STUDIO.md). The last section contains the commands to resume. Earlier checkpoints describe the evidence available at the time.

The original Portuguese engineering plan is preserved in RF_antenna_simulator_from_scratch.md. Read it and this log before resuming.

## 2026-12-19, initial inspection

The workspace contained the plan alone. No AGENTS.md or prior source tree was present. Linux 7.2.15-4-omarchy, Omarchy 4.5.0, x86-64, Intel Core Ultra 9 285K, 24 logical CPUs with AVX2, 131271644 KiB total and 116612280 KiB available at inspection. Odin dev-2026-12. Checked compiler flags with `odin help build` and `odin help test`. This was the baseline before implementing M0 and M1.

## M0 and M1

Built with `odin build cmd/rf -debug -out:rf-debug` and `odin build cmd/rf -o:speed -define:RF_BUILD=-o:speed -out:rf`. `odin test cmd/rf -all-packages -out:rf-test` passed five tests including T00, polynomial T01, T02, T03, T04 and resource-only T14. Fixed syntax and addressability errors, then corrected directory creation for repeated outputs.

- `./rf-debug estimate --mom 100000` refused 400000000000 B (372.529030 GiB) at 83.423696 GiB available to the job, exit 3. `./rf estimate --fdtd 878,878,878` estimated 80.685157 GiB. No field or matrix allocations.
- `./rf demo halfwave --out reports/halfwave` returned D 1.640922376985, 2.150880375 dBi and HPBW 78.077719 degrees. Midpoint D 1.640922376985. Peak RSS 4726784 bytes, 0.00129 s through report writing.
- `./rf demo hertzian --out reports/hertzian` returned D 1.5, 1.76091259 dBi and width 90 degrees. Both results use prescribed currents. No fed solution was used for these tests.

Next command at this checkpoint was `odin test src/numerics` for M2.

## M2

`odin test src/numerics`, `odin test src/mesh` and `odin test src/mom_wire -all-packages` passed. Fixed an Odin reserved identifier and an unaddressable array in a test. T01 checks polynomial degrees through 2n-1 for n=1..32 at 1e-12, a pivoting complex system with three right-hand sides, residual <=1e-11, and singular rejection. Mesh tests include reversed orientation, continuity, free ends by construction, crossing and coincident rejection. The reduced-kernel integrals passed an independent panelled two-dimensional order-64 check at offsets -2..3 with 1e-11 relative to the scalar integral. A displaced filament gave the equivalent self distance to within 1e-10. No independent physical measurement is implied.

At this point the next checkpoint was T05 with the section 6 JSON case.

## M3

The debug build ran `./rf-debug validate cases/dipole_300mhz.json`, `./rf-debug converge cases/dipole_300mhz.json --segments 32,64,128 --out reports/dipole` and `./rf-debug verify --suite reference`. The initial convergence run took 0.179 s through CSV writing, peak RSS 5881856 B, solver arena 553904 B, estimate 17416440 B. Corrected unknown-field handling, JSON temporary allocation ownership and a field/index error. No test threshold was relaxed.

- T05 passed at all five fixed-geometry frequencies (270 to 330 MHz in 15 MHz increments). At 300 MHz, Z changed from 81.026094 + j44.601628 to 81.348122 + j45.354981 to 81.521332 + j45.792390 ohm. Finest D 2.171644 dBi. Relative balance 3.248e-7. Maximum last-pair changes over the five points were 0.005689 relative Z, 0.002801 complex S and 0.000483 dB peak D. Doubling quadrature on the finest mesh changed relative Z by at most 3.72e-12.
- T06 passed at ten scaled frequencies against 1 GHz. At 250 GHz absolute delta S11 was 1.41e-13 and delta D was 5.78e-15 dB. This checks PEC scale invariance.
- NEC-2 printed example 1 without loading gave relative Z differences 8.1815%, 3.4243%, 3.0828% for 8, 16, 32 segments. See references/README.md. This is a separate comparison with a different wire and source. No claim of measurement agreement.

At this point the next checkpoint was T13 with two independently driven ports.

## M4

`odin test cmd/rf -all-packages -out:rf-test` passed 14 tests. `./rf run cases/monopole.json --out reports/monopole` returned 40.674061 + j22.677490 ohm and 5.181553 dBi at 300 MHz, consistent with half the equivalent full dipole impedance and twice its linear D. Ran cases/coupled.json, loop.json and yagi.json. Loop imbalance was 7.90e-8 including the 20 ohm load, Yagi imbalance 4.17e-6. T13 passed reciprocity, matrix passivity, mirror and permutation checks. The Touchstone test uses a hand-authored asymmetric fixture. No independent instrument file was supplied.

`./rf sweep cases/dipole_300mhz.json --out reports/sweep` used 30 knots and 29 midpoint probes, worst complex S error 0.000944188. The 64-segment reactance zero was 289.175735 MHz and the local reflection minimum 288.342979 MHz. Additional off-grid probes passed in the tests. These are numerical results. Multiwire mesh convergence and external network comparisons are pending. The grounded case is restricted to a vertical monopole, networks to two ports with equal real references.

At this point the next checkpoint was T07 for DC bar and coax.

## M5, bounded controls

`odin test src/static_em`, `./rf-debug static cases/static.json --out reports/static`, and `odin test src/mom_wire` passed. Fixed the unsigned shift count in the static report writer. T07 largest relative errors for 32, 64, 128 cells were 2.473e-4, 6.189e-5, 1.548e-5. The DC path returns only R, C per length, external L per length, potentials and fields. It is restricted to the specified one-dimensional reductions.

The separate single-cycle loop check compared extracted L against the same geometry's static vector potential at seven positive decades from 1 Hz to 1 MHz. At 1 Hz L was 1.08851885072e-6 H, estimated condition 89.68. At 1 MHz relative L change was 3.841e-5, relative Z difference against ordinary EFIE 3.21e-11. No radiated power qualification at these frequencies. General graph cycle decomposition remains open.

At this point the next checkpoint was T08 with the independently evaluated Mie series.

## M6, PEC sphere

`odin test src/mesh` and `odin test src/mom_surface -o:speed -define:MAX_LEVEL=2` passed. Fixed an invalid map field assignment. `./rf sphere --out reports/sphere` completed all 54 full solves, 18 ratios per mesh. T08 global relative L2 over sampled normalized cross sections fell from 15.0332% to 4.04606% to 1.01969% on 80, 320, 1280 faces. Peak on the last grid at 0.16364, independent Mie series 0.163623845. Run took 58.919 s, peak RSS 123744256 B, largest arena 119052296 B. The global norm is not a pointwise guarantee. At this checkpoint the cylinder comparison and wire-to-surface junctions had not been run. The later cross-engine study adds a specific ring source.

## M7 initial line

`odin test src/fdtd` and `odin test src/numerics` passed. T09 in 1D at normal incidence, 1 GHz and 80 cells/wavelength gave dielectric reflection -0.33230243 + j0.00021134 and PEC -1.0000030 + j0.0006354 for 12 CPML cells. Relative boundary reflection against a longer reference was -103.0 dB at that frequency. Also checked 18 and 24 cells. This does not qualify oblique incidence, broadband reflection, edges or corners. Radix-two FFT passed sinusoid and inverse checks.

## M8, guide

`odin test src/fdtd -o:speed -define:GUIDE=true` passed. Three full Yee grids, a sine-profile source and three modal planes. At 250 GHz, phase errors were -1.315763, -0.581666, -0.326884 degrees. On the finest grid abs(S11) was below 0.0007 across the three frequencies and maximum amplitude error was 1.12e-5. Last run took 0.916 s on 24 x 12 x 184 cells, arena 3318480 B. Repeated with `./rf guide --out reports/guide`.

## M8, exploratory antenna cases

- The initial 20 MHz patch sweep (reports/earlier/patch_10ns and reports/earlier/patch_25ns) exposed time-window sensitivity. Extended the final run to 25 ns and repeated at 2 MHz spacing with a 2.406 GHz Huygens monitor in reports/patch. The finest 104 x 104 x 46 grid returned 2.402 GHz (0.166% below the published plot label), abs(S11) 0.02214 and peak cut D 6.7691 dBi, roughly 0.23 dB below the visual reference. The last tenth of the record reached 0.000235 of peak voltage. The coarse 2.338 GHz minimum is 2.7% lower than the fine result. No independent complex curve or phase. T11 remains provisional despite nominal frequency and D agreement.
- `./rf horn --out reports/horn` ran four guide widths from 4 to 16 cells. The 16-cell case returned 23.94 dB at 220 GHz versus at least 25 dB reported, with 18.90 dBi aperture estimate and E/H widths 20.50/21.40 degrees. 12 cells gave 17.02 dB. The flare is insufficiently converged. `./rf horn --out reports/horn_fine --fine` adds a 20-cell check. See references/README.md for what can actually be compared.

## M6 to M8 follow-up

The command `./rf horn --out reports/horn_fine --fine` finished in 268.657 s on a 164 x 138 x 339 grid with peak RSS 838561792 B. Return loss at 220, 235 and 250 GHz was 27.378, 31.308 and 26.328 dB. The corresponding 16-cell values were 23.943, 43.145 and 26.070 dB. The difference near a weak reflection precludes a convergence claim. Fig. 7 H-plane measured width near 220 GHz is about 25 degrees, while the 20-cell aperture estimate is 21.14 degrees. Data interpretation and uncertainty are in references/README.md. No published phase was inferred.

`./rf scatter cases/plate_mm.stl --unit mm --hz 1e9 --out reports/plate` exercised ASCII STL, explicit units and open EFIE. Its two faces are an I/O control only. `./rf compare --out reports/compare` took 12.405 s and peak RSS 29011968 B. The 36-segment wire and 36-division ring-fed hollow cylinder gave 100.286 + j41.544 and 100.016 + j41.098 ohm respectively. Adaptive disjoint triangle integration changed the fine cylinder impedance from 100.029 + j41.106 ohm. The earlier calculation is in reports/earlier/compare. The 45-edge Yee result was 98.001 + j62.946 ohm. An axial edge has a changing effective radius and gap. The reactance discrepancy remains open.

The TMz cavity trace error decreased from 0.001743 to 0.000433 with 16 and 32 cells. Oblique Fourier-mode CPML tests returned -102.56, -89.55 and -71.85 dB at 0, 30 and 45 degrees. The 3D pulse test initially failed with a 0.754 tail ratio. A point-current pulse with nonzero time integral left static charge. Replacing the excitation by a temporal difference preserved the 0.01 criterion and yielded 0.003365. A passive Debye material interface at two shifted planes agreed within 0.001 complex reflection. This tests the coupled 1D implementation. The full 3D materials remain constant-permittivity plus conductivity.

## M9

- `./rf bench --threads 1,4,8,12,16,24` measured assembly, blocked LU, scalar and AVX2 matvec and Yee updates after warmup. See [measurements](reports/qualification/bench.txt). On the 511-unknown test, assembly took 5.17 ms using one worker and 1.71 ms using 24. The 24-worker run sampled all 24 CPU IDs. The vector matvec was slower and remains optional. Scalar blocked LU was about 14 GFLOP/s. The 48 cubed field test ran about 158 million cells/s in vacuum and 106 million with six CPML cells. Monitor-only and storage-only timing remain open.
- Restarted left-Jacobi GMRES and reference cross approximation passed comparisons with LU. The compressed multiply stored 11917 entries instead of 16129 for 127 unknowns. It needed 60 iterations to reach a true relative residual of 1.368e-10. Current, S and peak D differences were 1.74e-12 relative, 8.47e-13 absolute and 2.00e-14 dB. Dense setup and verification are still required.
- T14 stopped a batch after two points and refused an incompatible input. Resume reproduced all five uninterrupted port tables byte for byte. Cancellation occurs between frequencies.
- `./rf design cases/dipole_300mhz.json --index 2 --out reports/design` selected length 0.480102575162 m with abs(S11) 0.177762 at 64 segments and 0.177976 at 128. The project includes the reloadable case and 64 deterministic length perturbations.
- `./rf render cases/dipole_300mhz.json --index 2 --out reports/dipole` exported PNG images of currents and radiation. Inspected both this case and the Yagi. The PNG round trip, offline control responses and packet encoding passed. `./rf-debug window cases/dipole_300mhz.json --smoke` failed with Linux EPERM at the compositor socket in the sandbox. The live Wayland path remains untested. The editor supports preview length changes only.
- The exterior field probe passed the broadside far-limit check. Added line charge, matched effective area, directivity, gain, realized gain and a reflection-versus-mesh chart. No full polarimetric, multiport array or material catalogue qualification.

## M10 evidence snapshot

This is a research build. The [coverage matrix](CAPABILITIES.md) is authoritative for the sampled domain. It supersedes earlier checkpoint limitations only where later evidence is given. The library uses Odin base/core and Linux APIs. No external solver or automatic reference download is required. The initial input plan remains unchanged.

For the clean test, copied cmd, src, cases and references to a fresh temporary directory. No previous executables or reports were used. The following commands succeeded for the simulator.

```sh
odin build cmd/rf -debug -vet -out:rf-debug
odin build cmd/rf -o:speed -vet -define:RF_BUILD=-o:speed -out:rf
odin test cmd/rf -all-packages -debug -vet -sanitize:address -out:rf-test
odin test cmd/rf -all-packages -o:speed -vet -define:GUIDE=true -define:MAX_LEVEL=2 -out:rf-test
./rf-debug run cases/dipole_300mhz.json --out diagnostic
./rf run cases/dipole_300mhz.json --out optimized
./rf demo halfwave --out reports/halfwave
./rf converge cases/dipole_300mhz.json --segments 32,64,128 --out reports/dipole
./rf verify --suite fast
./rf verify --suite reference
```

40 tests passed under AddressSanitizer and 40 passed in the optimized suite including extended guide and sphere spot checks. Repeated both builds and both test suites in a fresh directory after the multiwire refinement update. Compared the six CSV tables for ports, currents, charge, power, pattern and mesh with `cmp`. All bytes agreed. Timings and memory samples are intentionally excluded from byte comparisons. The optimized three-mesh case took 0.056415 s through CSV export with peak RSS 5976064 B and solver arena peak 553944 B. See the [diagnostic log](reports/qualification/diagnostic.log), [optimized log](reports/qualification/optimized.log), [reference checks](reports/qualification/reference.log) and [host information](reports/qualification/environment.txt). The full sphere, patch, horn and cross-engine runs have their own manifests. Earlier runs remain in reports/earlier for comparison.

## Final M4 regression and open discrepancy

Multiwire refinement now scales every wire by the first wire's exact rational subdivision ratio. A mesh must preserve all port and load positions. The report compares common physical nodes, flags significant reversing current changes and applies the complex S criterion to every network entry. T13 mirror, permutation, passivity and reciprocity checks passed at 285, 300 and 315 MHz.

The coupled dipole study initially failed at 8, 16, 32 segments. At 16, 32, 64 the 285 MHz peak-D change grew between pairs. Kept these reports in reports/earlier. The [32, 64, 128 study](reports/coupled_study/report.md) passed all three frequencies. Worst absolute change in any S entry was 0.004762. The run took 11.93 s with 7335936 B peak RSS.

The [loaded square](reports/loop_fine/report.md) is **inconclusive**. Its relative impedance change grew from 0.00224 to 0.00282 to 0.00391 over 16, 32, 64, 128 segments per side. The two finest h/a ratios were 7.8125 and 3.90625. The 128-segment doubled quadrature change was below 1e-12 relative, with a backward error below 2e-16. The [unloaded repeat](reports/loop_unloaded/report.md) still showed a growing change. The load alone cannot explain this trend. The reduced kernel near bends and the delta feed are candidate causes. The numerical criterion was retained, so the loop convergence commands return exit 4. These diagnostic runs are separate from the 40 passing regression tests. No automated optimization is enabled for loops.

## Root Makefile

GNU Make 4.4.1 and Odin dev-2026-12 were used to check the [Makefile](Makefile). The default target builds the optimized executable. `make check`, both builds, `make test` (40 tests per configuration), `make verify` (fast and reference), `make check-reports`, `make demo` and `make bench THREADS=1` succeeded. A fresh copy also passed case validation with `make run ARGS="validate cases/dipole_300mhz.json"`. In that copy `make clean` removed the executable and preserved the case and generated reports. Use `make help` for the target list.

## 0.2 implementation session, 2026-12-19

Re-ran the 40-test optimized baseline and reproduced the original point-fed loop exit 4 before changing the code. Preserved the native CPU and thin-LTO Makefile flags present at the start. All new code remains Odin with base/core and Linux APIs.

- Added an optional circumferentially averaged same-line kernel and a normalized uniform impressed field over a fixed width. The current is tested against the same source vector. A distributed series load adds the corresponding rank-one impedance. For 32, 64, 128 segments per side, the ring kernel alone still failed the point-source trend. The 15.625 mm distributed source and load passed with both kernels. Last relative Z changes were 0.000161 for the averaged and 0.000154 for the reduced model. The two sources represent different physical assumptions. The point case is retained as a failed study.
- The balanced spiral now has a generated centre bridge, explicit junctions, two arms and optional axial rise. Fixed-polygon current convergence passed at 2.2, 2.45 and 2.7 GHz on 2, 4 and 8 bridge segments. Separate geometric studies used 24 through 144 chords per arm. See reports/refinement.
- Implemented disjoint Yee worker slabs and tested bitwise equivalence to serial fields. Added fixed-width dual-cell deposition, independent substrate and lateral mesh control, physical air buffers, Mur comparison and full-sphere normalized complex fields. Added two-plane discrete TE10 extraction, fixed-thickness horn walls and optional exterior currents with a PEC image closure.
- Native RF Studio includes a CPU TrueType renderer, geometry and field views, parameter editing and headless exports. Direct desktop access remains blocked with EPERM. The sandbox also denied sends over a private test socket. A deterministic in-memory Wayland exchange now checks request order and input dispatch. The editor workflow test exercises edit, undo, redo, invalid input, saving, asynchronous solving and replay.

### Measurements and validation at the end of 0.2

The [sensitivity audit](reports/refinement/README.md) is generated by `make assess`. [Study notes](reports/refinement/NOTES.md) explain the controls. The following commands reproduce the core new results. Use fresh output directories to retain historical evidence.

```sh
./rf converge cases/loop_distributed.json --segments 32,64,128 --out reports/check_loop
./rf studio cases/spiral.json --study --index 1 --export --out reports/check_spiral
./rf design cases/spiral.json --index 1 --out reports/check_radius
./rf simulate cases/patch_fine.json --out reports/check_patch
./rf simulate cases/horn_28.json --out reports/check_horn
./rf simulate cases/horn_exterior.json --out reports/check_exterior
./rf low cases/low_loops.json --out reports/check_cycles
```

- The radius search used 100 ohm throughout. On the fixed 36-chord polygon it reduced abs(S11) from 0.877896 to 0.246744 at 2.45 GHz. Doubling current subdivisions gave 0.247066. The independent 120-chord discretization gave -11.766 dB. The selected case is [available here](cases/spiral_2450mhz.json).
- The finest patch (144 x 144 x 67) gave 2.418 GHz, 6.75097 dBi at 2.406 GHz. The peak frequency shift is within the provisional reference target. Against the 2-layer baseline, full-curve complex RMS changed by 0.161. The wide source gave 0.231. CPML thickness changed the same metric by 1.01e-6. Mur gave an apparent power excess of 1.74%. That run is a boundary diagnostic.
- The 28-cell horn used 224 x 188 x 470 cells and 2120519680 B peak RSS. The two modal sections agreed within 0.000213, but the 250 GHz return loss moved by 2.18 dB from 24 to 28 cells. The longer guide and thicker wall runs isolate physical sensitivities. The 112-node exterior calculation reached stable angular power relative to 84 nodes. The earlier 28 and 64 node checks are retained. The highest-order exterior run took 173.53 s with 1159475200 B peak RSS.
- T11 and T12 were rerun as separate controls using `rf patch`, `rf horn` and `rf horn --fine`. A CLI ordering issue for --fine was corrected. Two interrupted background jobs were restarted and their completed reports checked. The parametric cases add complete angular maps. Reopening historical two-cut data as a full sphere is rejected.
- The wire graph decomposition now constructs independent global cycles, with a two-cycle low-frequency control validated numerically against direct EFIE at 1 MHz. At 1 Hz only inductive behavior is resolved. The original point-source loop remains inconclusive on [retest](reports/refinement/point_recheck/report.md).
- Current and charge traces, mesh graphs, modal results and antenna views are in the [gallery](reports/studio/README.md). Added cancellation, direct handles, per-job memory checks and export replay protection. The raw PNG samples were checked after lossless compression. System fonts are read locally. `make studio` opens the interactive application, and `make gallery` works without a compositor.
- The [native benchmark](reports/qualification/v02/bench.txt) recorded scalar and AVX2 matvec, blocked LU, worker placement, Yee with 1 to 24 workers, monitor-only time, CSV conversion and buffered file writing. The 48 cubed grid peaked near 636 million cell updates per second in this short run. Do not extrapolate to large grids.

In a clean copy, built both executables and ran all 59 tests with AddressSanitizer and the optimized extended controls. Compared six diagnostic and optimized CSVs byte for byte, ran the reference suite, tested a gallery and reopened the saved current data. See [diagnostic](reports/qualification/v02/diagnostic.log), [optimized](reports/qualification/v02/optimized.log), [reference](reports/qualification/v02/reference.log) and [host](reports/qualification/v02/host.txt) records. Project output defaults to reports/work to keep the included gallery intact.

## Studio window sizing, 2026-12-19

Studio now requests maximization before the first Wayland surface commit. `./rf studio --fullscreen` requests fullscreen at launch and F11 switches modes. The editor uses the configured size for its shared-memory buffers, layout and pointer mapping. The small standalone wire preview retains its fixed dimensions.

The in-memory protocol test covers startup in both modes, F11, resize with an outstanding buffer, reuse of released object IDs and a zero-size suggestion. Rendering tests cover 1280 by 720, 1024 by 768 and 1920 by 1080. The spiral handles snapshot matched the original 1440 by 900 PNG byte for byte in both modes. All 61 tests passed in diagnostic and optimized builds. The fast and reference verification suites passed. Live `--smoke` attempts in both modes returned EPERM at the compositor connection in the sandbox. Desktop confirmation remains open.

## RF Studio 0.3, 2026-12-19

### Implementation

- Added [material inputs and source data](MATERIALS.md). A solid round wire has frequency-dependent internal impedance, a signed segment mass contribution and independent integrated heating. This includes spirals, image monopoles, junctions, low-frequency graph solves and two-port excitation. Finite-metal STL scattering uses an impedance EFIE.
- Added one-layer patch laminate presets, custom bulk conductivity and loss tangent, 24-pole surface admittance histories, and a thick-conductor check. Finite horn walls use the inner axial sheet model with the documented PEC exceptions. Preserved the original reference geometries.
- Added the horizontal, vertical, RHCP, LHCP, RHEP and LHEP drive choices for two-port wires and the same analyzer choices on every full field. Added ellipse ratio, tilt, actual two-port power and voltage output, and total plus six projected directivities. Stored complex fields support reanalysis of earlier output. The matched network remains separately available. Standalone `rf render` shares the analyzer settings and parallel angular sampling. Source reports show ellipse parameters only for elliptical drives.
- Added process-affinity worker selection with a 24-CPU ceiling, `--threads all` and the **All CPUs** control. Explicit positive budgets remain effective. Work is divided across wire rows, surface face colors, trailing LU updates, far-field samples, angular rules, Yee rows, monitor arrays, angular CSV formatting and JPEG blocks. Removed the repeated pairwise junction search and indexed wire metal contributions by segment. Progress and manifests report average process occupancy.
- Added the native baseline JPEG encoder, `IMAGE_FORMAT=png`, `IMAGE_FORMAT=jpeg`, `JPEG_QUALITY=86`, build configuration tracking and independent decoding. The [archive migration](reports/qualification/v03/image_conversion.log) converted 96 generated RGB images, updated local links and reduced the original 24,392,075 bytes to 7,049,316 bytes. The scientific tables remain separate.

### Executed checks

- [Builds and logs](reports/qualification/v03/README.md) cover `make check`, optimized and diagnostic builds, 73 tests with AddressSanitizer, 73 optimized tests in each format, fast and reference suites, `make assess` and `make bench`. A clean copy exercised format switches without cleaning, both directions of result reopening, numerical comparisons and a 36-file conversion. All 19 compared PNG/JPEG numerical tables matched. The format and quality errors in the log are expected negative tests.
- A [copper wire, three boards, aluminum horn and plate study](reports/materials/README.md) records the applicable controls. The 1 GHz normal incidence test resolved 1 + Gamma within 1% of the analytical shunt sheet result. A new complete PEC sphere sweep gave finest relative L2 0.010196919 against Mie. The three 25 ns board spectra and the horn spectrum matched their previous worker partition byte for byte. The short preset checks are unsuitable for physical inference due to the voltage tail.
- [Six crossed-dipole drives](reports/polarization/README.md) had identical matched S data. At 300 MHz in the specified +z reference, circular drives yielded an axial ratio of 1.00631 and zero-tilt 2:1 ellipse drives yielded 2.00007. These are numerical results on that mesh. The automated test checks per-port power, handedness and projection.
- [Spiral medians](reports/qualification/v03/spiral.csv) were 2.3923, 0.4109 and 0.1705 seconds with 1, 8 and 24 workers. Eight tables matched across all nine trials. The copper spiral study used 21.16 busy CPUs on average. The 24-worker team can occupy every CPU during large parallel phases. With a [four-CPU affinity mask](reports/qualification/v03/affinity.log), automatic startup and `--threads all` chose four and `--threads 1` chose one. Five crossed-dipole tables matched across 1, 4 and 24 workers. Timing depends on synchronization, available work and bandwidth.
- The Studio control tests exercise metal, substrate, conductivity, undo, worker selection and drive versus analyzer settings. Inspected the new patch editor and tilted polarization views. The live smoke command still returned EPERM from the sandbox. Headless checks and protocol replay passed. There is no experimental qualification.

## Regenerating the report archive, 2026-12-19

- Added `make regen_reports`, `make -s list_reports`, `make clean_reports` and `make test-reports`. The [report guide](reports/README.md) lists the controls and scope. The [catalog](src/report_plan/plan.odin) enumerates 101 jobs with 1,199 output paths in a single raster format. It includes built-in reference problems, explicit case files, the spiral chord series, material controls, six two-port polarizations, a tilted ellipse, Studio views and the sensitivity assessment.
- Each solver runs in a separate process with its own memory ceiling. Jobs publish from private directories. Eight intentional convergence diagnostics require an explicit inconclusive status and complete files when the solver returns 4. A separate invalid-input test stopped the batch while keeping the previous report. Resume uses output presence and size and is intended only for unchanged inputs. Cleanup checks paths, preserves unrelated files and handles both image suffixes.
- Preserved the original 0.1 patch and horn control folders as [patch](reports/earlier/patch/report.md), [horn](reports/earlier/horn/report.md) and [fine horn](reports/earlier/horn_fine/report.md). Their grid or port models differ from the current controls. Earlier cross-engine and patch trials, handwritten notes and historical qualification records remain available. Historical paths in previous session notes describe the layout at the time.
- The previous default Studio output combined a patch and leftover helix files. Their inputs and numerical data matched the two separate gallery projects. Their run-specific timing fields differed. Future regeneration and cleanup exclude `reports/work` so a personal project cannot be replaced by an example.
- Restored the exterior horn comparison at 28, 64 and 112 quadrature nodes. The 21-node check paired with 28 uses a full angular rule to accommodate the equatorial sample. The Studio Solver panel exposes the same settings. The original and regenerated exterior spectra matched byte for byte. The full-field comparison remains numerical.
- `make check` passed. Both solver test builds passed 74 tests, including integration-order selection and Studio control changes. The fast and reference suites passed. Report tests cover output ownership, raster naming, diagnostic handling and replay guards. A cleanup trial protected extra files and detected a symlink before any deletion. A second cleanup removed zero outputs. An intentionally absent authored file failed the compact audit as expected.

### Archive verification and cleanup

The isolated rebuild completed all 101 steps with recovery across interruptions. It included the independently started 28-cell horn. The full audit verified 1,199 expected files and the general audit checked 1,286 files and 598 links. The regenerated tree occupied about 475 MiB including the new surface-current exports. Replaying the corrected horn current view, logarithmic horn cut and helix current view reproduced the original centre plot pixels. A separate PNG exercise checked the alternate catalog and wire exports. The full numerical batch used JPEG.

Across 336 corresponding tables, 870,970 rows were compared using the matching scientific columns for spectra, ports, network matrices, currents, meshes, cuts, complex angular fields and surface currents. The maximum abs(new-old)/max(1,abs(old)) was 9.31e-14. The generated sensitivity summary matched byte for byte. Timings, host memory, newly added columns and the superseded reference methods were excluded. These checks cover numerical reproduction, with physical qualification unchanged.

All three report-driver tests passed for both raster configurations. The source copy had 1,240 report files totalling 211,958,508 bytes before cleanup. The verified catalog removed 1,136 generated files. The 25 mixed scratch files were checked separately against the two gallery projects and removed. The resulting 80 files total 913,210 bytes including the new guide. There are no raster images or SVG files left in the compact tree. A second cleanup removed zero files. The normal audit reports 174 links to named on-demand outputs. It still rejects unknown missing links.

## Resume here

Read the original engineering plan and [capability matrix](CAPABILITIES.md). Repeat the approved checks from the repository root.

```sh
make test && make verify && make check-reports
```

Run `make regen_reports` to rebuild the complete example archive before opening saved result links. The final step runs the assessment and checks every catalog file. Use `make assess` alone only when the refinement data already exist. Run `make clean_reports` to return to the compact source layout.

To revisit 0.3, start with `make studio PROJECT=cases/patch_copper.json` or `make studio PROJECT=cases/crossed.json`. Keep output separate from archived studies. For laminate development, compare multi-frequency measured permittivity and loss with the one-frequency conductivity model. Resolve the conductor edges and test the horn sheet treatment on a known lossy waveguide before interpreting wall loss. The [test summary](reports/qualification/v03/README.md) records the current timing boundaries.

The next engineering problem is convergence of reflected power from the stepped horn walls. Start by reproducing the last fine result with `./rf simulate cases/horn_28.json --out reports/horn_recheck`. Compare a conformal or boundary-fitted treatment with the preserved fixed-wall controls at the same port planes. For the patch, keep the same physical feed footprint while resolving its current distribution and the conductor edges at finer spacing. Obtain the independent complex port curve before scoring external RMS. A mathematical point source on the square remains a distinct unresolved case. The finite-width field model is not a physical slot. The earlier physical feed discrepancy in the cross-engine dipole also remains open.

The live desktop window needs testing on an accessible compositor. The concrete smoke command is `./rf studio cases/spiral.json --smoke`. There are still no independent calibrated antenna measurements, review sign-off, unrestricted arbitrary CAD scenes or a general broadband dispersive material library. No whole-band qualification has been issued.
