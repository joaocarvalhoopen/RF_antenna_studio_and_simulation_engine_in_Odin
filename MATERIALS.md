# Conductors and PCB substrates

Use **Geometry → Metal** in Studio. In patch projects, choose **Substrate** in the same panel. Select **Custom** to edit measured values. Save the project to preserve dimensions, material selection and the frequency used to model dielectric loss. Existing projects with ideal conducting boundaries still work.

```sh
make
./rf studio cases/patch_copper.json
./rf studio cases/horn_aluminum.json
./rf studio cases/spiral_copper.json
./rf converge cases/dipole_copper.json --segments 32,64,128 --out reports/my_dipole
./rf simulate cases/patch_fr408hr.json --out reports/my_board
./rf scatter cases/plate_mm.stl --unit mm --hz 1e9 --out reports/my_plate --metal Copper --polarization rhep --axis-ratio 2 --tilt 30
```

## Metals

The [Odin catalog](src/materials/materials.odin) uses nominal, rounded bulk conductivities near room temperature. These engineering values vary with alloy, temperature, purity and fabrication. See the [metal conductivity table](https://www.thoughtco.com/electrical-conductivity-in-metals-2340117) and the [Iowa State materials lecture](https://class.ece.iastate.edu/ee330/lectures/EE%203300%20Lect%2010%20Fall%202025.pdf#page=55).

| JSON name | Conductivity in S/m | Studio value in MS/m |
|---|---:|---:|
| PEC | Ideal boundary | No loss |
| Copper | 58000000 | 58 |
| Aluminum | 35000000 | 35 |
| Silver | 63000000 | 63 |
| Gold | 41000000 | 41 |
| Custom | Positive user input | S/m divided by 1000000 |

Choose the field names for the project family.

| Project | Name | Custom conductivity | Where it acts |
|---|---|---|---|
| [Wire](cases/dipole_copper.json) | `wires[i].material` | `wires[i].conductivity_s_m` | Each solid round conductor |
| [Spiral](cases/spiral_copper.json) | `material` | `conductivity_s_m` | Both arms and the feed bridge |
| [Patch](cases/patch_copper.json) | `metal` | `metal_conductivity_s_m` | Patch and finite ground sheet |
| [Horn](cases/horn_aluminum.json) | `metal` | `metal_conductivity_s_m` | Inner axial walls of the guide and flare, exposed flange in aperture mode |
| Imported STL | `--metal Custom` | `--conductivity` in S/m | Impedance contribution on the surface mesh |

Named metals use their catalog values. Custom values must be finite and positive. The patch's separate `conductivity_s_m` belongs to the **dielectric**. For a wire, finite conductivity changes both resistance and reactance through the internal impedance. Compare `metal_W`, load power, accepted power and radiated power in `power.csv`. The image plane for a monopole stays ideal.

The field solver represents smooth, electrically thick metal through a surface impedance. For patch foil use `foil_m` in metres, default 35e-6. For horns use `wall_m`. The grid calculation requires conductivity between 1e5 and 1e9 S/m and at least four skin depths at the lowest requested frequency. Thickness checks the validity of the approximation. Increasing already thick patch foil does not vary its sheet impedance. The horn wall dimension also determines the staircased geometry. Transverse risers and outer faces remain PEC. The exterior horn keeps the ideal flange required by the image construction. Imported meshes have no thickness metadata, so the user must establish the thick-conductor assumption.

## Substrates

The rectangular patch supports one homogeneous isotropic layer. Its physical thickness is `thickness_m`. The integer `substrate_cells` controls resolution through that layer. The entries below are nominal data points. Rogers process Dk and design Dk can differ. Board construction, orientation, test method and frequency all matter.

| JSON name | Relative permittivity | Loss tangent | Published characterization |
|---|---:|---:|---|
| Air | 1 | 0 | Ideal lossless reference |
| FR408HR | 3.68 | 0.0092 | [Isola FR408HR](https://www.isola-group.com/pcb-laminates-prepreg/fr408hr-laminate-and-prepreg/) at 2 GHz |
| RO4003C | 3.38 | 0.0027 | [Rogers process data](https://tools.rogerscorp.com/acs/properties/laminates/index.aspx) at 10 GHz |
| RO4350B | 3.48 | 0.0037 | [Rogers process data](https://tools.rogerscorp.com/acs/properties/laminates/index.aspx) at 10 GHz |
| RT5880 | 2.20 | 0.0009 | [RT/duroid 5880](https://www.rogerscorp.com/advanced-electronics-solutions/rt-duroid-laminates/rt-duroid-5880-laminates) at 10 GHz |
| Custom | `epsilon_r` | `tan_delta` | Supply data for the actual stackup |

The input alias `FR4` selects FR408HR. Different FR-4 constructions can have substantially different properties. Select Custom for another laminate. A named preset supplies its own permittivity and loss tangent. Omit the bulk conductivity or set it to zero. Selecting a preset in Studio initializes the loss reference to the current monitor frequency. An explicit reference stays fixed when moving the monitor.

Use these fields in a copy of the [sample patch](cases/patch_copper.json) to model an example board with your own measured constants.

```json
{
  "metal": "Custom",
  "metal_conductivity_s_m": 55000000,
  "foil_m": 0.000035,
  "substrate": "Custom",
  "epsilon_r": 4.15,
  "conductivity_s_m": 0,
  "tan_delta": 0.016,
  "loss_reference_hz": 2450000000
}
```

For Custom, supply `epsilon_r >= 1`, `0 <= tan_delta < 1` and nonnegative bulk conductivity. If the measured loss tangent already includes conductive loss, leave bulk conductivity at zero to avoid counting it twice. The solver uses

```text
sigma_total = conductivity_s_m + 2*pi*loss_reference_hz*epsilon0*epsilon_r*tan_delta
tan_delta_effective(f) = sigma_total / (2*pi*f*epsilon0*epsilon_r)
```

The match to an entered loss tangent with zero extra conductivity holds at one frequency. The characterization frequency in the catalog identifies the data source. The chosen loss reference sets where the solver reproduces the supplied tangent. Moving that reference cannot supply missing measurements. For a wide sweep, obtain frequency-specific data and check sensitivity with separate runs. There is no fitted broadband dispersion, roughness, plating stack, magnetic loss, anisotropic weave or thermal feedback in these models.

## What was checked

The [material experiments](reports/materials/README.md) include analytical limiting cases, a sheet reflection calculation, power closure, three board runs, an aluminum horn and a copper spiral. They establish specific numerical checks and illustrate parameter sensitivity. Calibrated antenna measurements and lot-specific laminate characterization remain open. See [the implementation manual](HOW_ALL_IT_WORKS.md) for the equations and [the capability matrix](CAPABILITIES.md) for the evidence limits.
