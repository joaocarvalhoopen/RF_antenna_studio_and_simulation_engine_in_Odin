# RF Studio user guide

RF Studio is a local parametric editor and field viewer for the [Odin simulator](README.md). It shares the CPU solvers with the command line. Work from the repository root so the included presets are available. No browser, web server, external plotting tool or GPU is used.

The [gallery](reports/studio/README.md) and saved-results examples use files created by `make regen_reports`. The desktop editor opens directly from a case without those files.

## Start with a project

```sh
make
./rf studio cases/spiral.json --out reports/work
./rf studio cases/patch.json --out reports/work_patch
./rf studio cases/horn.json --out reports/work_horn
```

Studio requests a maximized window by default. To start in fullscreen, run `./rf studio --fullscreen` or `make studio STUDIO_ARGS=--fullscreen`. Wayland chooses the final window dimensions. The workspace adapts when the window changes size. Headless snapshots and gallery images stay at 1440 by 900 pixels.

Choose the project menu at the top to switch among the supplied antennas. The default output location is `reports/work`. Use a distinct output directory for each project you want to keep. Switching a modified preset saves the current input before loading another. **Save project** writes input.json in the output directory. It does not modify the source case. Open that saved file with the same studio command. Save before closing the window.

The editor reads system TrueType fonts from the common Noto Sans, Liberation and DejaVu locations in [the font loader](src/studio/type.odin). The renderer handles the printable ASCII used in the controls. It does not implement complex-script shaping. The live window requires access to the local Wayland compositor and shared memory. The development sandbox denied the compositor connection. In-memory protocol replay and headless rendering cover most application logic, with desktop behavior still to verify.

## Editing controls

| Control | Action |
|---|---|
| F11 | Switch between fullscreen and maximized mode. |
| Geometry / Source / Solver | Select the editable parameter group. Scroll the left panel to access longer lists. |
| Numeric cell | Click, type a number, then press Enter. The first typed character replaces the old value. Tab commits and advances. Escape abandons the edit. |
| Minus and plus | Step a value in the displayed unit. For choices, cycle among supported values. |
| Handles or H | Show draggable controls. The label is also a drag target. |
| Drag the scene | Orbit the camera. The wheel changes zoom. Use XY, XZ or YZ for an orthographic direction. R resets the view. |
| Mesh or M | Display wire nodes or construction guides on the patch and horn. The horn drawing is nominal geometry. Its simulated walls are staircased. |
| Undo / Redo or Z / Y | Restore the previous or next input state. A drag is one editing action. |
| Save project or S | Save the current project as input.json. |
| Run simulation or Enter | Start a background solve. Input editing is suspended while a worker owns the calculation. |
| Cancel solve or Escape during a calculation | Request a cooperative stop at an update or solve boundary. Cancelling a large matrix solve can take time. |
| Mesh study | For wires and spirals, compare half, current and double subdivision counts. Repeat the finest with higher quadrature. |
| Tabs or keys 1 to 6 | Geometry, radiation, cuts, network, currents and diagnostics. Unavailable views stay disabled. |
| F or frequency strip | Select a computed field frequency. |
| Network plot | Click or drag to read the nearest solved port sample. A patch port cursor can differ from its field monitor frequency. |
| Solver → All CPUs | Use every CPU in this process's affinity mask up to 24. A positive CPU workers value limits the job. |
| Geometry → Metal | Choose ideal or finite metal. Custom exposes conductivity in MS/m. |
| Source → Drive H / V | Set coherent excitation in a two-port wire project. |
| Polarization analyzer | Change the component in Radiation and Cuts. Elliptical channels expose analysis ratio and tilt. |
| Export views | Write JPEG or PNG views for the selected frequency and component under views/. |
| Q or Escape outside an edit | Close the window. |

When an input changes, previous fields are discarded in the editor. This prevents a modified shape from being paired with a stale solution. Console input errors identify the offending field. Use Undo if an intermediate dimension is invalid. The resource display estimates solver memory and shows grid dimensions or wire unknowns. A mesh study separately checks the larger final solve before allocation.

## Editable models and assumptions

Project numbers are in SI. Controls label their display units. A value of 2.45 in a GHz field is stored as 2450000000 Hz. The program recognizes the schema by its top-level keys and rejects unknown data. Unsupported combinations fail before solving.

### Wires and junctions

Start from [the fed dipole](cases/dipole_300mhz.json), [Yagi](cases/yagi.json), [coupled dipoles](cases/coupled.json), [monopole](cases/monopole.json) or [distributed loop](cases/loop_distributed.json). Each selected wire has an identifier, endpoints, radius and subdivision count. Endpoint dragging moves coincident ends together in the camera plane. The upright monopole preserves its normal direction. The ground is an ideal infinite PEC plane. Wire thickness in the drawing is exaggerated for readability.

Add or remove lines, two-terminal joins, frequencies, ports and series loads. A join connects oriented ends. The physical positions must coincide. Additional branches can be specified by extending the same junction's ends array in JSON. The field group exposes each terminal reference. Keep all identifiers unique. Removing a referenced wire requires repairing the affected references. A port has an ID, wire, zero-based node, peak complex voltage, positive real reference and source type. The supported reference network has one or two ports. With **embedded** selected, port one is excited and port two terminated. Other modes drive both ports with a specified wave combination. Both independent columns are in network.csv.

The ideal delta_gap_node projects onto a single interior node. The uniform_field option applies a specified total voltage over a centred axial interval of width_m. Wire metal remains continuous. A positive load width applies the same integration rule to a series impedance. At zero width a load is nodal. The kernel selector supports reduced and circumference. Select metal separately for each wire. Finite metals contribute series impedance and dissipated power. See [the conductor guide](MATERIALS.md). Use the existing JSON outputs list to select the original CSV exports. Full-field runs additionally store the data needed by the visualizer.

### Spiral or helix

[The spiral](cases/spiral.json) has two opposed wire arms, linear radial growth and a balanced bridge. Adjust turns, inner and outer radii, wire radius, rise per arm, handedness, chord count, electrical subdivisions, voltage, reference resistance, operating frequencies, worker count and RAM limit. Drag inner and outer controls in a plan view for direct radial changes. Positive rise creates a three-dimensional winding. [The helix](cases/helix.json) uses equal radii and nonzero rise. This family is a wire antenna model. Printed metal spirals with dielectric backing require surface or grid geometry.

Use [the copper winding](cases/spiral_copper.json) to include internal loss throughout both arms and the bridge. The bridge has twice the segments per chord. Mesh study keeps the polygon fixed. Increasing the number of chords changes the polygon itself. Test both. A useful starting point for the 100 ohm example at 2.45 GHz is [the radius-search candidate](cases/spiral_2450mhz.json).

```sh
./rf design cases/spiral.json --index 1 --out reports/my_radius_search
./rf studio --results reports/my_radius_search --view network --index 1
```

### Rectangular patch

[The patch file](cases/patch.json) sets the two patch and board dimensions, dielectric thickness, relative permittivity, conductivity, feed coordinates, source width, reference impedance, frequency limits, monitor frequency, observation time, XY cell size, number of substrate cells, air clearance, absorber cells, CPU workers and memory limit. Handles adjust the source position or the centred metal rectangle. The substrate has a full ground sheet on its underside. The scalar square source deposits current by area overlap. A zero width uses linear deposition.

Open [the copper board](cases/patch_copper.json) for the RO4003C example. In **Geometry**, change **Substrate** to Air, FR408HR, RO4003C, RO4350B, RT5880 or Custom. Custom exposes relative permittivity, bulk loss in mS/m and loss tangent. **Loss anchor** sets the frequency of the effective conductivity conversion. Thickness sets the dielectric height, and foil thickness sets the conductor applicability check. The [material guide](MATERIALS.md) explains the single-layer approximation and source data.

The time solver produces 1001 complex port samples. One full field map and one top sheet current distribution are accumulated at monitor_hz. Change that frequency and rerun to obtain a different field. The source spectrum is a Gaussian-modulated cosine spanning the chosen band. The time record determines spectral resolution. Set the optional mur switch for the first-order boundary control. The CPML cell count then specifies the extra air cells up to that outer wall.

### Rectangular pyramidal horn

[The standard horn](cases/horn.json) sets both guide and aperture dimensions, flare and straight lengths, nominal wall thickness, air clearance, three ascending frequencies, observation time, guide cells, absorber cells, worker count and memory. The aperture and guide handles change the mouth and straight feed. Only propagating single-mode TE10 frequencies within the program's maximum are allowed. The impedance shown is the discrete modal reference, which varies with frequency.

Try [aluminum walls](cases/horn_aluminum.json) for the finite-metal boundary on inner guide and flare surfaces. The stepped risers and outer faces remain ideal. Aperture projection is faster and omits the exterior walls. [The exterior case](cases/horn_exterior.json) adds surrounding fields and closes the surface by reflection in an infinite PEC flange. That remains an idealized launcher. When exterior fields are enabled, **Solver → Polar nodes** cycles through 28, 64 and 112 quadrature nodes. The default is 112. The smaller rules reproduce the earlier angular sensitivity studies. Both paths calculate inner wall current on the flare. Samples exclude the transverse risers of the staircased wall. The two modal probes check the throat reference independently of the visible pattern.

## Choosing a polarization

For a two-port project such as [crossed dipoles](cases/crossed.json), orient port 1 for H and port 2 for V in the intended direction. Choose **Source → Drive H / V** and run the solver. Right and left elliptical excitation expose major-to-minor axis ratio and tilt from H toward V. A ratio of 1 gives circular excitation. `--drive` accepts `horizontal`, `vertical`, `rhcp`, `lhcp`, `rhep` and `lhep`. The chosen values set the two incident waves. Coupling, orientation, propagation and unequal element patterns determine the actual far field. The first port's voltage sets the combined incident scale. The second specified voltage is retained for schema compatibility.

In **Radiation** and **Cuts**, the right panel projects the saved complex field onto the selected polarization. This works for wires, patches, spirals and horns. Changing this analyzer never changes the source. It can reveal a weak response even if the total pattern is strong. The total peak shown above it stays fixed. Use the plus and minus controls for an elliptical analyzer. The supported analyzer range is 1 through 100 for the linear axis ratio and -180 through 180 degrees for tilt.

The local basis is H = phi and V = -theta. At a pole the azimuth fixes the reference axes. For exp(+jwt) the right-handed minor component lags by 90 degrees in this basis. The [six solved examples](reports/polarization/README.md) show how the direction and the feed choice matter.

```sh
./rf studio cases/crossed.json --drive lhep --axis-ratio 3 --tilt 25 --metric lhep --view cuts --solve --index 1 --out reports/example_ellipse
./rf studio --results reports/example_ellipse/solution --metric rhcp --view radiation --index 1 --snapshot --out reports/other_sense
```

The first command sets both source and analyzer parameters. With `--results`, omit `--drive`. `--axis-ratio` and `--tilt` then affect only analysis. Network charts and `ports.csv` report matched input properties. See `active_ports.csv` for actual two-port terminal data, including the individual incident, reflected and accepted powers. `power.csv` accounts for both terminals.

## Workers and progress

`threads: 0` in JSON requests all allowed CPUs, capped at 24. Omission has the same effect. Wire projects place threads inside `limits`. Saved projects record the resolved count. For an older one-worker input select **Solver → All CPUs** or run `./rf studio cases/spiral_copper.json --threads all`. Use `--threads 8` to set a smaller budget. The progress bar shows work completed and mean busy CPUs from process CPU time divided by elapsed time. The footer includes export time. The solver manifest has a narrower timing interval. A small problem may complete before all workers get useful ranges. See [the benchmark](reports/qualification/v03/README.md).

## Reading the plots

See the [generated horn cuts](reports/studio/horn/cuts/studio.jpeg) for an example at 250 GHz.

- **3D Radiation** uses a radius proportional to field magnitude and a colour scale for relative power. The logarithmic view maps -40 to 0 dB to radial distance. Total directivity at its peak is shown separately. At a pole the azimuth is undefined.
- **2D Cuts** shows the two principal meridians. The opposite half of a polar cut uses phi + 180 degrees. The Cartesian display shows theta from 0 to 180 degrees. Linear cuts use relative power. Linear, circular and elliptical components share the total-field peak. The inverse axial ratio display uses normalized inverse squared ratio as the power-like quantity.
- **Network** shows reflection magnitude, impedance, VSWR, a Smith chart and wrapped reflection phase. Sample markers are direct calculations. Curves connecting them are visual guides. Near a reflection zero, phase is unreliable. VSWR display is limited to 100 and reflection to a -100 dB floor. The exported complex responses are authoritative.
- **Currents** shows wire magnitude in 3D and separate real and imaginary wire current and charge traces. Wire order follows the input. Adjacent trace indices can belong to distinct wires. Patch currents refer to 1 V port voltage. Horn surface samples refer to 1 V/m incident modal electric field at the throat. Surface colours use a square-root contrast scale. See the [patch](reports/studio/patch/currents/studio.jpeg) and [horn](reports/studio/horn/currents/studio.jpeg) examples.
- **Diagnostics** includes the display-map integral check, the actual field frequency, numerical residuals and power metrics where supported. Completed wire studies include impedance, peak directivity and S11 versus mesh. FDTD diagnostics give actual dimensions, time step and step count. The report records boundary and port assumptions.

## Batch and headless use

```sh
./rf studio cases/spiral.json --handles --snapshot --out reports/shape
./rf studio cases/spiral.json --study --index 1 --export --out reports/winding
./rf simulate cases/patch.json --out reports/board
./rf studio --results reports/board --view network --snapshot --out reports/board_view
./rf studio --results reports/board --metric theta --db --view radiation --snapshot --out reports/component
./rf studio --results reports/studio/horn/solution --view currents --index 1 --snapshot --out reports/walls
```

Use --solve for one input mesh, --study for the wire refinement sequence or --results DIR to reopen an existing solution. They are separate modes. `--snapshot` writes `studio.jpeg` by default. Compile with `make IMAGE_FORMAT=png` for `studio.png`. `--export` writes all available gallery views in the same format. Both builds can reopen either solution using its numerical files. Use --azimuth, --elevation and --zoom for a reproducible camera. `--metric` accepts total, theta, phi, horizontal, vertical, rhcp, lhcp, rhep, lhep and axial. --view accepts geometry, radiation, cuts, network, currents and diagnostics.

Studio solves write a solution/ subdirectory. A direct rf simulate command writes into its supplied directory. Each completed project has an input.json, manifest.json, spectrum.csv and one field_NNN.csv per monitor. Angular CSV rows include linear total directivity and complex normalized theta and phi components. Their squared magnitudes sum to D. New files append six projected directivities. The two elliptical columns use a 2:1 ellipse at zero tilt from H. Studio recomputes other settings from the complex fields. The CSV tilt_deg column gives the actual field ellipse from theta toward phi, with the angle defined modulo 180 degrees. These are normalized fields, so they cannot supply absolute V/m at a known range. Surface files contain the position, spatial extent and three complex sheet-current components. Wire outputs also have metrics.csv, traces.csv and line_charge.csv for replay. A present INCOMPLETE marker prevents replay. Legacy two-cut files cannot reconstruct a full sphere.

[Gallery](reports/studio/README.md) · [Study comparison](reports/refinement/README.md) · [Equations and limitations](HOW_ALL_IT_WORKS.md) · [Coverage matrix](CAPABILITIES.md)
