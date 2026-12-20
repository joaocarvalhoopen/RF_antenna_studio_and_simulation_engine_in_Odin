# RF antenna studio and simulation engine in Odin
RF antenna simulations from 0 to 250 GHz.

## Description
Design wire antennas, printed patches and pyramidal horns locally on Linux x86-64. The native editor and the command line share the same Odin solvers. Start with the [editor guide](STUDIO.md), [example gallery](reports/studio/README.md) or [numerical sensitivity audit](reports/refinement/README.md).

[Materials and substrates](MATERIALS.md) · [Polarization examples](reports/polarization/README.md) · [Run history](PROGRESS.md) · [Evidence and limitations](CAPABILITIES.md) · [Architecture and theory](HOW_ALL_IT_WORKS.md) · [Reference sources](references/README.md)

## Screen shoots

![./rf_studio_000.jpeg](./rf_studio_000.jpeg) <br>

![./rf_studio_001.jpeg](./rf_studio_001.jpeg) <br>

![./rf_studio_002.jpeg](./rf_studio_002.jpeg) <br>

![./rf_studio_003.jpeg](./rf_studio_003.jpeg) <br>

## Rebuild the example reports

The project ships without the generated tables and images. Run `make regen_reports` from the project root to populate the report links and [Studio gallery](reports/studio/README.md). The full batch includes long horn and patch studies. Studio and individual simulations work without the batch.

```sh
make clean
make
make regen_reports
```

Use `make regen_reports REGEN_RESUME=1` to continue an interrupted rebuild with unchanged inputs. `make clean_reports` removes generated outputs while preserving the cases, historical records, notes and Studio workspace. See the [report guide](reports/README.md) for coverage, image formats and recovery.

## Start the editor

Studio requests a maximized window at launch. Press **F11** to toggle fullscreen, or start in fullscreen with `make studio STUDIO_ARGS=--fullscreen`.

```sh
make clean
make
make studio
make studio PROJECT=cases/patch_copper.json
make studio PROJECT=cases/horn_aluminum.json
make studio PROJECT=cases/crossed.json
```

The editor writes new work to `reports/work` by default. Set `STUDIO_OUT` in Make or `--out` at the command line to keep projects separate. Choose **Handles** to drag geometry, edit numerical fields on the left and select **Run simulation**. Use the frequency selector below the model. The **Mesh study** button performs three direct wire solves and a higher-order quadrature repeat. A changed input invalidates the displayed solution.

On a headless machine use the same renderer through the command line. The first example reopens a calculation created by `make regen_reports` without rerunning the solver. The second runs a new wire project and writes the gallery to a separate directory.

```sh
make
./rf studio --results reports/studio/patch/solution --view radiation --snapshot --out reports/my_patch
make gallery PROJECT=cases/spiral_2450mhz.json STUDIO_OUT=reports/my_spiral STUDIO_ARGS="--index 1"
```

The desktop path needs a Wayland session. The renderer reads installed TrueType faces such as Noto Sans and Liberation Mono. No font library is linked. The sandbox denied a live display connection with EPERM. The headless renderer, keyboard and pointer state transitions and an in-memory Wayland protocol replay were tested.

**Evidence matters.** The patch and horn are functioning numerical models with user-editable dimensions and excitation settings. Their published comparisons have specific limitations. The [patch studies](reports/refinement/README.md) demonstrate sensitivity to feed area and mesh. The horn's return loss remains sensitive to stepped walls. No model in this project has calibrated experimental qualification.

## Conductors, substrates and polarization

Select **Geometry → Metal** for PEC, copper, aluminum, silver, gold or custom conductivity. Patch projects have a **Substrate** control for named laminates or measured dielectric properties. See the [material data and model assumptions](MATERIALS.md) and [computed comparisons](reports/materials/README.md).

Choose **Source → Drive H / V** on a two-port wire antenna to set the incident waves. Use **Radiation** or **Cuts** to analyze horizontal, vertical, right or left circular and right or left elliptical components on any saved full field. For example, solve a 2:1 ellipse tilted 30 degrees, then view the opposite circular component without recomputing.

```sh
make
./rf studio cases/crossed.json --threads all --drive rhep --axis-ratio 2 --tilt 30 --metric rhep --solve --view radiation --index 1 --snapshot --out reports/my_crossed
./rf studio --results reports/my_crossed/solution --metric lhcp --view cuts --index 1 --snapshot --out reports/my_cut
./rf render cases/crossed.json --index 1 --metric rhep --axis-ratio 2 --tilt 25 --out reports/my_component
```

The standalone `rf render` command uses the selected wire project's own drive. Its `--metric` changes the displayed component of the solved field. See the [rendered example](reports/polarization/component/view.md).

## CPU use and images

All bundled antenna cases now request the CPUs available to the process, up to 24 on the target machine. Choose **Solver → All CPUs** or pass `--threads all` in Studio to override an earlier project saved with a smaller count. The status bar reports mean busy CPUs. A 24-worker team can use all cores during parallel work. Source injection, synchronization, pivot selection and ordered output limit average occupancy. See the [timing measurements](reports/qualification/v03/README.md).

```sh
make IMAGE_FORMAT=jpeg JPEG_QUALITY=86
make gallery IMAGE_FORMAT=png PROJECT=cases/crossed.json STUDIO_OUT=reports/my_png
make studio IMAGE_FORMAT=jpeg
```

JPEG at quality 86 is the default for all raster exports. `IMAGE_FORMAT=png` selects lossless PNG. Changing the setting triggers a rebuild without cleaning. For direct Odin builds use `-define:RF_IMAGE_FORMAT=png` or `-define:RF_IMAGE_FORMAT=jpeg -define:RF_JPEG_QUALITY=86`. The quality range is 1 through 100. Use the same flags on subsequent Make invocations. CSV, JSON, Touchstone and vector SVG outputs retain their own formats. Studio reloads numerical data from either build.

`make convert-reports` converts the project's RGB PNGs under `reports/`, verifies JPEG decoding and dimensions, updates local Markdown links and removes the converted originals. It refuses conflicting JPEGs. Use `odin run cmd/convert_reports -o:speed` to create verified JPEG copies while retaining the PNGs and links. Normal builds leave existing images alone. The [first conversion](reports/qualification/v03/image_conversion.log) reduced 96 images from 24,392,075 to 7,049,316 bytes.

## Build and test

With GNU Make installed, run `make` for the optimized executable or `make debug` for the diagnostic build. Use `make test` for both package test configurations and the report checks, `make verify` for the scientific suites and `make help` for all targets. For example, `make run ARGS="validate cases/dipole_300mhz.json"` passes a command to the simulator. The direct Odin commands below also work without Make.

The tested machine was an Intel Core Ultra 9 285K with 24 logical CPUs and 125.19 GiB visible to Linux, running Odin dev-2026-12. Build from the project root. All product and test sources are Odin. Dependencies are the Odin runtime, base and core packages and Linux system interfaces. No package installation, network access, GPU or external solver is needed.

```sh
odin version
odin build cmd/rf -debug -vet -out:rf-debug
odin build cmd/rf -o:speed -vet -define:RF_BUILD=-o:speed -out:rf
odin test cmd/rf -all-packages -debug -vet -sanitize:address -out:rf-test
odin test cmd/rf -all-packages -o:speed -vet -define:GUIDE=true -define:MAX_LEVEL=2 -out:rf-test
./rf version
./rf verify --suite fast
./rf verify --suite reference
```

The [diagnostic log](reports/qualification/v03/diagnostic.log) and [optimized log](reports/qualification/v03/optimized.log) cover material models, power balance, polarization, parallel execution, codecs, window sizing and controls. The reference command includes the three guide meshes and a sphere resonance control. The full 54-solve sphere sweep and longer antenna comparisons are separate commands below. The interactive desktop is optional. [Test logs and measured timings](reports/qualification/) are included.

The full batch runs `make assess` automatically. Once the studies exist, that command recomputes only the comparison tables in `reports/refinement`. After generating reports, run `make check-reports` from the repository root to check local document links, CSV column counts, JSON, Touchstone, JPEG, PNG and SVG structure.

## First wire calculation

```sh
./rf demo hertzian --out reports/hertzian
./rf demo halfwave --out reports/halfwave
./rf validate cases/dipole_300mhz.json
./rf estimate cases/dipole_300mhz.json
./rf run cases/dipole_300mhz.json --out reports/run
./rf converge cases/dipole_300mhz.json --segments 32,64,128 --out reports/dipole
./rf render cases/dipole_300mhz.json --index 2 --out reports/dipole
```

The [half-wave demo](reports/halfwave/report.md) gives 2.150880 dBi and 78.077719 degrees with a prescribed sinusoid. See its [angle CSV](reports/halfwave/pattern.csv) and [linear polar plot](reports/halfwave/pattern.svg). It has no feed impedance.

The [fed case](cases/dipole_300mhz.json) uses fixed length 0.499654096667 m, radius 0.0002 m, 1 V peak, a central ideal gap and a 50 ohm reference. At 300 MHz the numerical mesh study gave the following direct solves.

| Segments | Feed node | R (ohm) | X (ohm) | Peak D (dBi) |
|---:|---:|---:|---:|---:|
| 32 | 16 | 81.0261 | 44.6016 | 2.17053 |
| 64 | 32 | 81.3481 | 45.3550 | 2.17125 |
| 128 | 64 | 81.5213 | 45.7924 | 2.17164 |

The last pair changed complex impedance by 0.503% and complex S11 by 0.00243. Relative power imbalance was 3.25e-7. These values establish numerical behaviour for this model. The project has no independent experimental qualification.

The [reflection plot](reports/dipole/reflection.svg) is generated by the three-mesh study.

## Choose a calculation

| Task | Command | Evidence |
|---|---|---|
| Estimate dense storage | `./rf estimate --mom 100000` | Expected exit 3, 372.529 GiB before allocation |
| Estimate grid and monitor storage | `./rf estimate --fdtd 211,211,211 --monitors 669336,251` | Planning assumptions only |
| Two-loop low-frequency solve | `./rf low cases/low_loops.json --out reports/low_loops` | [Impedance by decade](reports/low_loops/report.md) |
| DC bar and coax | `./rf static cases/static.json --out reports/static` | [T07](reports/static/report.md) |
| Coupled dipoles | `./rf run cases/coupled.json --out reports/coupled` | [S, Y and Z](reports/coupled/network.csv) |
| Coupled refinement | `./rf converge cases/coupled.json --segments 32,64,128 --out reports/coupled_study` | [Three converged frequencies](reports/coupled_study/report.md) |
| Loaded loop | `./rf run cases/loop.json --out reports/loop` | [Power balance](reports/loop/power.csv) |
| Infinite PEC ground | `./rf run cases/monopole.json --out reports/monopole` | [Image solution](reports/monopole/report.md) |
| Three-element Yagi | `./rf render cases/yagi.json --index 0 --out reports/yagi` | [View](reports/yagi/view.md) |
| Exterior E and H in SI | `./rf probe cases/dipole_300mhz.json --point 0.1,0,0 --out reports/probe` | [Complex fields](reports/probe/fields.csv) |
| Adaptive one-port sweep | `./rf sweep cases/dipole_300mhz.json --out reports/sweep` | [Resonance, minimum, band](reports/sweep/band.md) |
| Single-frequency length search | `./rf design cases/dipole_300mhz.json --index 2 --out reports/design` | [Refinement and tolerances](reports/design/design.md) |
| Imported PEC surface | `./rf scatter cases/plate_mm.stl --unit mm --hz 1e9 --out reports/plate` | [Two-triangle smoke case](reports/plate/report.md) |
| Sphere scattering | `./rf sphere --out reports/sphere` | [T08](reports/sphere/report.md) |
| Empty PEC guide | `./rf guide --out reports/guide` | [T10](reports/guide/report.md) |
| Three dipole models | `./rf compare --out reports/compare` | [Model discrepancies](reports/compare/report.md) |
| Parametric spiral | `./rf simulate cases/spiral.json --out reports/my_spiral` | [Three-level study](reports/studio/solution/report.md) |
| Spiral radius search | `./rf design cases/spiral.json --index 1 --out reports/spiral_design` | [Candidate and refinement](reports/spiral_design/design.md) |
| Parametric patch | `./rf simulate cases/patch.json --out reports/my_patch` | [Spectrum, field and current](reports/studio/patch/solution/report.md) |
| Parametric horn | `./rf simulate cases/horn_exterior.json --out reports/my_horn` | [Exterior field study](reports/refinement/horn_exterior112/report.md) |
| Printed patch | `./rf patch --out reports/patch` | [T11 controls](reports/refinement/patch_control/report.md) |
| Pyramidal horn | `./rf horn --out reports/horn` | [T12 controls](reports/refinement/horn_control/report.md) |
| Finer horn | `./rf horn --out reports/horn_fine --fine` | [20 guide cells](reports/refinement/horn_control_fine/report.md) |
| CPU measurements | `./rf bench --threads 1,4,8,12,16,24` | [Medians](reports/qualification/v03/bench.txt) |

The original [point-fed loop refinement](reports/loop_fine/report.md) remains inconclusive. The [fixed-width excitation and load](cases/loop_distributed.json) passed a separate [32, 64, 128 study](reports/refinement/loop_distributed/report.md). The impedance changes grow with further refinement, even though the balance passes. The standalone loop command computes one mesh. A study with `--segments 32,64,128` returns 4 and records the failed trend.

The parallel [sphere repeat](reports/materials/sphere_regression/report.md) took about 8.3 s on the target machine. The parallel 20-cell aperture horn control took about 87 s. The 28-cell sweep point and exterior-field experiments can take several minutes. Read the manifests for measured run costs. Use a fresh output directory to avoid mixing files from different runs. Commands replace their own named outputs.

## Input and output contract

- Patch, horn and spiral use [separate compact schemas](STUDIO.md). The commands `validate`, `estimate` and `simulate` recognize all four project families.
- The version 1 wire input is strict JSON. Copy a file from [cases](cases/) to retain all required fields. Identifiers use ASCII letters, digits, underscores and hyphens. The maximum JSON size is 1 MiB. Distances are metres, frequencies are strictly increasing in Hz, and complex voltages are pairs of real and imaginary parts.
- Use `mom_wire`, `exp(+jwt)` and `vacuum`. Each wire selects its own `material`. The special `vacuum_pec_z0` case supports a single normal monopole. Each straight wire has uniform segments, positive radius and oriented endpoints. The physical node index starts at zero on each wire. A refinement that moves a port or load is rejected. Junctions, an averaged kernel, distributed field sources and series RLC loads are optional. See [the loop](cases/loop.json).
- One or two ports are supported. Two-port S, Z and Y use independent excitations with equal real references. By default the second port is matched. With `drive_polarization` the first voltage sets the combined incident scale and the Jones vector sets both complex forward waves. The second specified voltage remains a required schema value. See `active_ports.csv` for actual voltages, currents and powers.
- Output selections are `ports`, `currents`, `charge`, `mesh`, `power_balance` and `far_field`. The current export includes line charge. Each run includes diagnostics in convergence.csv and metadata in manifest.json. The latter is written last. Check the exit status and report before consuming results. CSV blanks denote unavailable values. Zero reflection has an explicit flag. Touchstone files use Hz, S, real/imaginary pairs and a common real reference.
- `--index` selects a zero-based frequency. The CPU renderer accepts optional `--azimuth` and `--elevation` in degrees. The experimental `./rf window cases/dipole_300mhz.json` uses Wayland shared memory. Arrows rotate, F cycles frequency, minus and equals adjust a single dipole length, and Q or Escape closes the preview. Changes stay in memory. The sandbox denied a live compositor connection. Image export and the control logic were tested independently.
- DC has its own schema and solver. A wire sweep containing zero is rejected with a request to separate DC. The dedicated reference commands retain fixed controls. Use the parametric files for other antennas. The 250 GHz upper input bound does not certify calculations throughout the interval. Read [CAPABILITIES.md](CAPABILITIES.md) before relying on any result.

## Batch recovery

```sh
./rf batch cases/dipole_300mhz.json --out reports/batch
./rf batch cases/dipole_300mhz.json --out reports/batch --resume
```

To stop after the current frequency, place an empty file named CANCEL in the batch directory. Remove that marker before resuming. Each completed point has a separate folder. Resume checks the program version, exact input bytes, completed count and presence of manifests. It does not resume a partial LU or a time-domain step.

| Exit | Meaning |
|---:|---|
| 0 | Requested calculation or check completed. Exploratory commands can succeed with unqualified results. |
| 2 | Invalid input or unsupported case |
| 3 | Insufficient planned memory |
| 4 | Numerical failure or failed applicable criterion |
| 5 | Cooperative cancellation |
| 6 | Reserved for a missing external reference |
| 7 | File or display error |

For the next development session, read [PROGRESS.md](PROGRESS.md) and the original [engineering plan](RF_antenna_simulator_from_scratch.md). The simulator and all documentation added by the project are in English.

## License
MIT Open Source license

## Have fun
Best regards, <br>
Joao Carvalho
