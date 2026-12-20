# How RF works

This manual describes the implemented code, the quantities it estimates and the experiments that bound its interpretation. All formulas are plain text. In a formula, j is the imaginary unit, ^ denotes a power, * denotes multiplication, conj is complex conjugation and abs is complex magnitude. A superscript written as ^T means transpose and ^H means conjugate transpose.

Generated result links require `make regen_reports`. The [report guide](reports/README.md) distinguishes fresh simulations from the original historical records.

## 1. Follow one calculation through the program

Consider the [300 MHz case](cases/dipole_300mhz.json). It is one physical wire at five frequencies. The middle frequency defines its half-wavelength length. All five solves use that same length and radius.

1. [The command dispatcher](cmd/rf/main.odin) reads the host, selects the requested calculation and converts errors into exit codes. A frequency is selected by its index only in commands that solve one member of a sweep.
2. [Input processing](src/io_rf/input.odin) checks document size, tokens, nesting, duplicate names, field types, required keys, exact vector lengths and physical compatibility. A typed second pass creates the model. This extra pass avoids silent acceptance of unknown keys by the standard struct decoder. The additional parsing time is small for bounded case files.
3. [Mesh validation](src/mesh/wire.odin) checks endpoints, radius, contact, names, feed locations and connectivity. [Resource planning](src/runtime_rf/resources.odin) counts degrees of freedom before allocating a matrix. A normal 64-segment open dipole has 63 unknowns. A 128-segment dipole has 127.
4. [The run coordinator](src/io_rf/wire.odin) opens temporary tables, creates a new arena for each frequency and mesh and passes the allocator into the field engine. The run result borrows mesh and matrix slices from this arena. The writer consumes them before destruction. Scalar summaries and graph data outlive the individual solves. Frequencies are sequential.
5. [Assembly and solution](src/mom_wire/solve.odin) build the integral equation, estimate symmetry and conditioning, factor the original matrix's copy and solve for current. [Radiation](src/mom_wire/radiation.odin) integrates those complex current coefficients. [Port processing](src/ports/waves.odin) uses the current at the same feed used for excitation.
6. [Convergence analysis](src/mom_wire/analysis.odin) compares three spatial meshes and repeats the finest at a higher quadrature order. Separate angular rules test the power integral. A failed gate returns an error while retaining available diagnostic rows.
7. Tables are closed and renamed, then the report and manifest are written. A completed file can be replaced individually. There is no directory-wide transaction. A different case should use a different output directory.

At 300 MHz the last order-32 solve gave I = 0.0093245343 - j0.0052378034 A for V = 1 V. Dividing V by I gives 81.521332 + j45.792390 ohm. Accepted power from the same phasors is 0.00466226717 W. Independent angular integration gave 0.00466226868 W. The small excess is visible in [power.csv](reports/dipole/power.csv). Rounding efficiency down to one would hide that discrepancy.

## 2. Package boundaries and implementation choices

| Package | Owns | Advantage | Cost or limitation |
|---|---|---|---|
| cmd/rf | Commands, flags and exit status | Scripts can distinguish input, budget and numerical errors | Linux-specific host and window integration |
| base | Units, vector algebra, constants and structured issues | One convention across the engines | Changing signs or units requires retesting every consumer |
| model | Version 1 wire descriptions | Typed model shared by validation, mesh and solvers | DC and fixed reference problems use separate, narrower inputs |
| materials | Metal conductivity, skin effect and nominal laminates | Reusable constants across engines | Scalar, smooth and nonmagnetic assumptions |
| parallel | CPU affinity, dynamic work queues and process timing | Uses heterogeneous workers without changing reduction order | Barriers and task dispatch cost time |
| mesh | Oriented lines, connectivity, half-edge incidence and STL | Checks topology before solving | Exact endpoint matching requires clean geometry |
| numerics | Gauss rules, transforms, dense LU, GMRES and block compression | Every numerical step can be inspected and tested | Maintenance and performance are the project's responsibility |
| static_em | Stationary conservative flux calculations | No small-frequency substitution | Symmetry-reduced bar and coax only |
| mom_wire | Thin-wire potentials, port solves and fields | Open space uses a radiating Green function | Dense storage, approximate transverse current model |
| mom_surface | Triangular Galerkin integrals and scattering | Explicit surface currents and geometry | Singular integration and dense factorization are expensive |
| fdtd | Yee fields, absorbers, material updates and monitors | One time record supports many frequencies | Smallest spatial step restricts the whole explicit time loop |
| ports and post | Network waves, reference patterns and beam metrics | Can be tested without a field solve | Complex reference impedances are outside this model |
| runtime_rf | Memory inventories, host probes and limits | Can refuse impossible jobs early | Estimates depend on available memory at sampling time |
| io_rf | Serialization, reports, case studies and execution policy | Engines do not write files or depend on a window | More coordination code and schema checks |
| studio | Project inputs, undo/redo, background solves, camera, charts, font rasterization and pointer control | The same view can be inspected without a compositor | Fixed logical window, simple ASCII font outlines and a limited set of parametric families |
| view | SVG, projection, depth rasterization, JPEG, PNG and optional Wayland client | No graphics stack or GPU dependency | CPU rendering and a small platform-specific protocol implementation |
| verification | Reproducible scientific controls and benchmarks | Runs offline | Independent measurements still require external evidence |

Dependencies point from commands to coordinators to engines and shared mathematics. Engines have no user interface dependency. Benchmarks and reference checks call the same numerical procedures used by the product. The core library provides system calls, memory, files, timing, threads, basic math, SIMD types, JSON and the CRC used in PNG. Codec tests and the report checker decode the output through the independent Odin core PNG and JPEG readers. No third-party field, geometry, algebra, Fourier or plotting code is linked.

Scientific values use f64 and complex128. A complex128 has two 64-bit components and occupies 16 bytes. Integers serve indexing, storage sizes, protocol fields, pixels, discrete random state and identifiers. The target CPU has heterogeneous cores. Worker order never defines matrix entry order. The scalar implementation remains the production reference.

## 3. Physical conventions and method selection

Lengths are metres, frequencies Hz, angles radians internally, time seconds and conductivity S/m. Cartesian axes form a right-handed frame. Theta is measured from +z. Phi runs from +x toward +y. Single-wire far fields rotate the polar axis to the oriented wire. Coordinates in the current drawing and probe output are global.

The real field is Re(E * exp(+j*omega*t)). A forward outgoing spherical wave has exp(-j*k*r)/r dependence. Time analysis uses exp(-j*omega*t). A passive dielectric has negative imaginary permittivity in this convention. For positive omega, a conductivity contributes -j*sigma/omega to complex permittivity. Counting the same loss again as an imaginary dielectric part doubles attenuation.

```text
c0 = 299792458 m/s
mu0 = 1.25663706127e-6 H/m
epsilon0 = 1 / (mu0*c0^2)
eta0 = mu0*c0
omega = 2*pi*f
lambda0 = c0/f
k = omega/c0
```

The independent constants use the [2022 CODATA adjustment](https://physics.nist.gov/cuu/pdf/RevModPhys.97.025002.pdf#page=45). At DC only the stationary equations apply. At positive frequency, the electrical length kL measures phase variation on the object. A real device can also have electrically small gaps, dispersive materials and losses that do not scale with wavelength.

Dedicated commands select the method explicitly. RF Studio chooses the compatible engine from the input schema. A wire sweep checks each segment length h, radius a and line length L. It requires h >= 2a, h <= lambda/8, ka <= 0.1 and 0.001 <= kL <= 8*pi. These implementation guards exclude extreme cases. They cannot establish accuracy. A separate low-frequency experiment uses an explicit loop decomposition. A positive input up to 250 GHz may still be rejected. Surface and FDTD commands implement the documented cases. An automatic general-purpose method selector and arbitrary 3D material scenes remain future work.

## 4. Analytical radiation controls

The Hertzian element has normalized intensity sin(theta)^2. The half-wave model prescribes a sinusoid along the axis. Integrating its phase gives the following normalized field.

```text
u = cos(theta)
F = cos((pi/2)*u) / sqrt(1-u^2)
  = sin((pi/2)*(1-abs(u))) / sqrt((1-u)*(1+u))
U_relative = abs(F)^2
```

The second expression avoids subtracting nearly equal trigonometric values at a pole. The limiting field is exactly zero at u = -1 or +1. The input voltage is unspecified, so neither analytic control produces an input impedance.

The solid-angle element sin(theta) dtheta dphi becomes du dphi after reversing the polar limits. Gauss-Legendre on [-1,1] and a periodic azimuth sum integrate the sphere. The roots come from Newton iteration on the Legendre recurrence. Each weight is 2 / ((1-x^2)*P_n'(x)^2). A separate uniform theta midpoint sum with 8192 intervals includes the sine factor explicitly. Bisection finds the power crossing U = Umax/2. For the symmetric cut, the width is 180 degrees minus twice the first crossing angle.

Directivity is 4*pi*U divided by total radiated power. In the normalized analytic case the integral has units of solid angle. The controls gave D = 1.5 and D = 1.640922377. Integration agreement tests normalization, poles and coordinate Jacobians. It does not test a voltage source.

## 5. Thin-wire method of moments

### Current and charge

In vacuum with the chosen time convention, the potentials give

```text
G(R) = exp(-j*k*R) / (4*pi*R)
A = mu0 * integral(I*t*G ds')
rho_line = -dI/ds / (j*omega)
Phi = integral(rho_line*G ds') / epsilon0
E_scattered = -j*omega*A - grad(Phi)
H_scattered = integral(grad(G) cross (I*t) ds')
```

Here t is the wire tangent and the primed coordinate labels source points. PEC requires a vanishing tangential total electric field outside the source. Approximate I by the sum of coefficients times continuous linear hats. A unit hat rises from zero to one then falls to zero. Each slope is plus or minus 1/h. There is no free-end current degree of freedom. On a segment the charge is constant and the current is linear.

Testing the negative scattered field with a real hat gives the applied voltage. Integration by parts moves the scalar-potential derivative onto the test function. Free-end terms vanish, neighbouring pieces cancel, and explicitly connected branches obey current conservation. With vector basis f and longitudinal derivative g,

```text
M_mn = double_integral(f_m dot f_n * G ds ds')
K_mn = double_integral(g_m * g_n * G ds ds')
Z_mn = j*omega*mu0*M_mn + K_mn/(j*omega*epsilon0)
     = j*eta0*(k*M_mn - K_mn/k)
Z*i = V*b
I_port = transpose(b)*i
```

M has dimensions of length, K of inverse length, and Z of ohms. The ideal nodal source has b equal to one at its basis and zero elsewhere. Using the same real weighting in the source and measurement makes the extracted current power-conjugate to the voltage. A finite physical gap would require its own geometry and source functional.

### Distributed excitation, ring kernel and winding geometry

The second source model applies a uniform impressed field along a continuous piece of wire of width w. Its integral equals the specified voltage V. On every intersecting piece, the exact integral of a linear shape is the overlap length times its midpoint value. The sign follows the local current orientation.

```text
b_m = integral_over_support(f_m dot t ds) / w
rhs_m = V*b_m
I_port = sum(b_m*i_m)
Z_load,mn = b_m*Z_load*b_n
P_load = 0.5*R*abs(sum(b_m*i_m))^2
```

The finite width is fixed in metres when the mesh changes. The rank-one load term follows by projecting the load voltage Z_load*I onto the same basis. The terminal checks include a series resistor at the drive. It must add precisely the specified resistance even when the interval spans several cells. This source preserves a voltage functional while suppressing the high spatial frequencies of the point drive. A true broken conductor with a physical slot or a coaxial feed is a separate model.

The optional same-line ring average replaces the reduced distance by a distribution of chord lengths on a circular surface of radius a.

```text
factor = 2*sin(theta)
R = sqrt((s-s')^2 + (a*factor)^2)
G_average = (2/pi)*integral from 0 to pi/2 of G(R) dtheta
```

Substitute theta = pi*u^2/2 to cluster nodes near the logarithmic endpoint. The exact mean of log(2*sin(theta)) on this interval is zero. Adding h*log(factor)/(2*pi) inside the self integral removes its dominant log term without changing the mean. For vector terms multiply by the linear-shape mass coefficients 1/3 and 1/6. The test compares the static result with a separate closed axial primitive and a cubic angular transformation. The mean-radius joint model remains in place at bends. The [four model comparisons](reports/refinement/NOTES.md) isolate a strong source-width dependence. The ring kernel alone did not establish point-source convergence.

The spiral generator samples t from zero to one. Each arm has angle sign*2*pi*turns*t, radius r_inner+t*(r_outer-r_inner), and z = rise*t. The second arm negates both transverse coordinates. Both arms point outward. An explicitly joined straight bridge between their starting points carries a balanced uniform-field drive. Positive rise and equal radii describe a bifilar helix. The number of chords sets the polygon approximation. Cells per chord independently set the linear current interpolation. A smooth-looking image cannot replace either refinement test.

The radius search evaluates 41 possible initial radii over 50 to 150 percent of nominal, subject to clearance and mesh limits. Three local scans reduce the spacing fivefold per pass. The objective uses only the target frequency and a fixed real reference. The best feasible sampled geometry then undergoes the ordinary mesh study across every input frequency. The [selected radius](reports/spiral_design/design.md) gives a single-frequency match, with a large mismatch remaining at the other two frequencies.

### Integration and topology

On a line, R = sqrt((s-s')^2 + a^2). This reduced kernel uses the physical radius to approximate the finite transverse distribution. It does not apply to a sheet. For local coordinates x and y in [0,1], let d = x-y and v = 1-abs(d). The scalar overlap has weight v. The equal-end shape products have weight v^3/3 + abs(d)*v^2/2. The unequal-end weights are v^3/6 plus either max(d,0)*v or max(-d,0)*v. These polynomial overlaps reduce the double integral to a one-dimensional integral over each half of [-1,1].

For offsets of zero or one segment use z = asinh((offset+d)*h/a). The differential dd divided by the dimensionless distance becomes dz. This removes the sharp inverse-distance factor. Distant pairs use direct Gauss integration. A separate order-64 panelled double integral in the tests keeps the original two linear factors. The uniform-line cache stores each signed offset once. The assembled matrix retains both triangles for a transpose check.

Distinct wires use tensor quadrature with recursive subdivision along the longer side near closest approach. Wires sharing an explicit junction use the mean radius as a local model for their pair interaction. This approximation needs further comparison for unequal radii and sharp bends. A junction with d branches has d-1 independent transfer currents. Each joins the first terminal to another, with signs chosen by the local wire directions. Summing oriented endpoint currents gives zero. Duplicate terminals, unintended contact and nearly overlapping branches are rejected. A loop closes through endpoint bases. Loads add R + j*omega*L + 1/(j*omega*C) to one diagonal entry. A zero component omits that component. A resistance dissipates 0.5*R*abs(I)^2 W.

For an upright monopole on an infinite PEC plane, a same-direction image supplies the lower half. The full dipole sees twice the physical drive. Its centre current equals the base current. The physical radiated power is half the full-space integral and the peak linear directivity doubles. Only upper-hemisphere samples and physical nodes are exported. Finite ground, soil and tilted monopoles are outside this implementation.

### Conductor loss in the wire equations

A PEC basis requires no internal voltage drop. In a homogeneous solid cylinder the field diffuses inward. The [material model](src/materials/materials.odin) uses the cylindrical solution described in this [internal impedance reference](https://theses.lib.polyu.edu.hk/bitstream/200/9364/1/991022096435603411.pdf#page=95). For radius a, conductivity sigma and relative permeability one,

```text
delta = 1/sqrt(pi*f*mu0*sigma)
x = (1+j)*a/delta
Rdc_per_m = 1/(pi*a^2*sigma)
Z_per_m = Rdc_per_m * (x/2) * I0(x)/I1(x)
Z_surface = (1+j)/(sigma*delta)
```

I0 and I1 are modified Bessel functions. Near zero, evaluate I0 and 2*I1/x by a power series. The first terms give Rdc_per_m + j*omega*mu0/(8*pi). For a/delta >= 18, divide asymptotic expansions with the common exponential cancelled. At high frequency Z_per_m approaches Z_surface/(2*pi*a). This retains the reactive contribution of the internal field while avoiding overflow in I0 and I1.

Each segment of length h adds Z_per_m*h/6 times the matrix [[2,1],[1,2]] in endpoint order. [The implementation](src/mom_wire/metal.odin) maps those endpoints through the signed wire and junction pieces. It indexes overlaps by physical segment. Different branches can have different metals. For the independent real power check, sum the following over physical segments with endpoint currents A and B.

```text
Pmetal_segment = Re(Z_per_m)*h*(abs(A)^2 + Re(A*conj(B)) + abs(B)^2)/6
```

This formulation leaves the exterior interaction kernel unchanged. Current crowding around the circumference, proximity loss in adjacent metal, plating and roughness require additional models. The explicit perfect ground stays ideal. [Material data](MATERIALS.md) and [loss experiments](reports/materials/README.md) identify the conditions tested.

### Linear solve and stability

[Dense matrices](src/numerics/dense.odin) are contiguous row-major complex arrays. LU selects the largest remaining column magnitude as the pivot, records row swaps, stores unit-lower factors below the diagonal and U on and above it. Forward and back substitution solve each excitation. Singular or non-finite systems fail. Transpose reciprocity means Z_mn = Z_nm. Conjugate symmetry would be a different condition.

```text
r = b - Z*i
backward = norm_inf(r) / (norm_inf(Z)*norm_inf(i) + norm_inf(b))
growth = max(abs(U)) / max(abs(Z)), reported with a lower floor of one
```

The vector norm is the largest complex magnitude. The matrix norm is the largest absolute row sum. A zero right side and zero solution have zero backward error. A nonzero residual with a zero denominator is invalid. The program can apply up to three residual corrections with the same LU. Alternating direct and adjoint solves gives a lower estimate of the one-norm condition number. The guard at 1e12 is conservative. A small backward error can coexist with poor physical modelling, an ill-conditioned problem or insufficient mesh resolution.

The [single-cycle control](src/mom_wire/low.odin) treats the square's all-ones circulation as exactly divergence free. The first basis is this circulation. The remaining independent columns use k*L times individual basis vectors, L = 1 m. The transformed equation factors out j*eta0*k. The loop row and column of the scalar operator vanish analytically before any subtraction. This avoids trying to resolve small magnetic terms by cancellation of large charge terms. The static check evaluates the vector potential at k = 0 without division by frequency. The 1 Hz to 1 MHz experiment measures inductance and overlap with the ordinary EFIE. It says nothing about resolving the tiny radiative resistance at 1 Hz. The general positive-frequency command now constructs a cycle basis directly from the wire mesh. In [graph.odin](src/mom_wire/graph.odin) the rows of D represent segments and each column is the signed integrated derivative of one current basis. Each piece contributes its orientation sign times plus or minus one. Row reduction splits independent columns from free columns. Setting a free coefficient to one and solving the pivot rows gives a vector in null(D). Independent such vectors span the loop space, including loops sharing a branch.

For the remaining coordinates take the pivot unit vectors scaled by k*L, with L the longest wire. In this basis, remove the zero rows and columns of the charge term analytically. The charge-carrying block is formed as (k*L)^2*M - L^2*K without ever forming K/k^2. The remaining matrix is transformed by the complete basis. Loads enter the vector block divided by j*k*eta0. Recover physical current by applying the basis and multiplying by V/(j*k*eta0). This path still assembles dense matrices and reports a residual in the transformed equations. Its present scope is one free-space RF port and 1e-14 <= kL <= 1. The [two-cycle graph](reports/low_loops/report.md) exhibits a tiny negative real roundoff term at 1 Hz. That term has no usable resistive interpretation. The imaginary part and its overlap check are the intended outputs.

## 6. Ports, near fields and radiation

All phasors are peak values. The reference resistance R0 is positive and real. With current entering the device,

```text
Zin = V/I
Yin = I/V
a = (V + R0*I) / sqrt(8*R0)
b = (V - R0*I) / sqrt(8*R0)
Gamma = b/a = (Zin-R0)/(Zin+R0)
Pinc = abs(a)^2
Pref = abs(b)^2
Pacc = 0.5*Re(V*conj(I)) = Pinc-Pref
S11_dB = 20*log10(abs(Gamma))
return_loss_dB = -S11_dB
VSWR = (1+abs(Gamma))/(1-abs(Gamma))
```

Open and short conditions give reflection +1 and -1. VSWR diverges at unit magnitude. Exact matching gives zero linear reflection and an unbounded logarithm. The code uses availability flags and empty CSV fields where a finite value is unavailable. The graph alone uses a display floor. The field-free 100 ohm test at a 50 ohm reference gives Gamma = 1/3, VSWR = 2 and Pacc/Pinc = 8/9.

For two ports, independent unit-voltage solutions with the other terminal shorted form the columns of the admittance matrix Y. Factor Y and solve for each unit current to obtain Z columns. Solve (I + R0*Y)*v = 2*e_j and subtract e_j from v to obtain column j of S. This construction uses the same real reference at both ports. The matched second-port solution obeys V2 = -R0*I2. The outgoing power at the passive terminal appears as a negative contribution to total accepted power. Network.csv labels row and column explicitly. Legacy Touchstone ordering is 11, 21, 12, 22. A synthetic asymmetric fixture detects a reversal that a reciprocal network would conceal.

For a reciprocal network the absolute difference between S12 and S21 should be small. For passivity form B = S^H*S. The largest eigenvalue of this two-by-two Hermitian matrix is (B11+B22+sqrt((B11-B22)^2+4*abs(B12)^2))/2. A value above one measures a possible excess of outgoing power for some combination of incident waves. Checking each entry alone can miss this.

### Coherent excitation of two ports

The [coupled solver](src/mom_wire/coupled.odin) first computes the network. A polarized excitation combines the same two independent solutions with one normalized Jones vector q. The input port order is H then V. If v is the first specified peak voltage and both references are R0,

```text
v_forward = v*q
v_return = S*v_forward
v_terminal = v_forward + v_return
i_terminal = Y*v_terminal
Pincident = sum(abs(v_forward)^2)/(2*R0)
Preflected = sum(abs(v_return)^2)/(2*R0)
Paccepted = 0.5*Re(sum(v_terminal*conj(i_terminal)))
```

The solver reconstructs both forward waves from the solved currents and checks Pincident - Preflected = Paccepted. Radiation and efficiency use the combined current. Matched S11 and Zin still characterize the network. The active voltage and current at either terminal can differ appreciably from the matched result. In an embedded run the specified voltage instead fixes the first terminal voltage and the other terminal sees R0. Those two normalizations generally supply different incident powers.

### Spatial fields

The exterior probe integrates the vector potential and its derivatives using actual observation distance. With d equal to the displacement from source to observer,

```text
grad(G) = -(1+j*k*R)*G*d/R^2
E = -j*omega*A - grad(Phi)
H = integral(grad(G) cross (I*t) ds')
```

The implementation subdivides segments near the observation point and compares Gauss orders 8 and 16. Samples inside a wire are refused. Very near the surface, the line-source approximation can dominate the numerical quadrature error. The far-limit test checks the sign and relative phase of E and H in the broadside direction.

For a distant observer in direction n, the path is approximately r - n dot x. Factoring out exp(-j*k*r)/r leaves a positive source phase.

```text
F(n) = integral(I(x)*t*exp(+j*k*n dot x) ds)
r*exp(+j*k*r)*E = -j*k*eta0/(4*pi) * (F - n*(n dot F))
U = (abs(r*Etheta)^2 + abs(r*Ephi)^2)/(2*eta0)
Prad = integral_over_sphere(U dOmega)
D = 4*pi*U/Prad
G = 4*pi*U/Pacc
Gr = 4*pi*U/Pinc
eta_rad = Prad/Pacc
eta_total = Prad/Pinc
Aeff = lambda0^2*G/(4*pi)
```

A uniform triangular hat transforms exactly to h*sinc(k*h*n dot t/2)^2 times the centre phase, with sinc(x) = sin(x)/x. Junction endpoints use the half-hat integral. Series expansions avoid cancellation for small arguments. A single wire is rotationally symmetric. Its numerical angular integral uses one azimuth. Multiwire power uses 32 polar nodes and 64 azimuths, compared with a 16 by 32 check. The peak search uses one-degree polar increments and sampled azimuths. Very narrow peaks can be missed. The wire CSV stores the complex coefficients after removing the common propagation factor. Aeff assumes matched, polarization-aligned reception.

For the first driven port with the other port matched, G uses net device acceptance and Gr uses the incident power at port one. The wire power imbalance is abs(Pacc-Prad-Pload-Pmetal)/Pacc. For PEC, Pmetal is zero. No clipping is applied. Relative balances become meaningless for vanishing accepted power, which the solver rejects. The half-power root and broadside polar graphic are restricted to appropriate axial cases.

## 7. Mesh studies, sweeps and design

A three-level study preserves the original rational location of every feed and load along the wire. The 300 MHz input moves from node 16 to 32 to 64 as the spatial resolution doubles. A nonintegral new node index is an error. For each frequency the main acceptance quantities are

```text
delta_Z = abs(Zfine-Zprevious) / max(abs(Zfine),1 ohm) <= 0.02
delta_S = abs(Sfine-Sprevious) <= 0.01
delta_D = abs(Dfine_dBi-Dprevious_dBi) <= 0.1 dB
power imbalance <= 0.02
backward error <= 1e-11
```

For multiple wires the command-line counts specify the first wire. All other subdivisions scale by the same rational factor. The greatest common divisor of the three subdivision counts gives the number of common intervals on each wire. The report compares complex nodal currents there. As a diagnostic, a reversal is flagged when both consecutive current changes exceed one percent of peak magnitude and their real two-component dot product is negative. The two-port study also checks the largest absolute change in any complex S entry. A shrinking-change requirement flagged the square loop even though its final pair was inside the absolute limits. The [loop report](reports/loop_fine/report.md) retains that failure.

The implementation additionally checks current symmetry for an unloaded centre-fed single wire, transpose error, positive resistance, angular variation and shrinking mesh differences. A second calculation at twice the quadrature order must change the metrics by no more than one tenth of the last spatial change, with small numerical floors. A change of direction or unusual local current oscillation still deserves inspection. The tests do not imply a bound on exact continuum error. In particular, making h small compared with the radius can generate spurious current in a reduced kernel.

The adaptive sweep evaluates both endpoints and solves the midpoint directly. It splits if the difference from linear interpolation in complex reflection exceeds 0.001. Leaf midpoints are held out of the returned knots. Local minima of abs(S11) use a bracketed ternary search. Reactance zeros and -10 dB band edges use bisection. The input frequencies, mesh and geometry define the search region. A very narrow feature can escape all probes. Increasing the initial sampling density is the appropriate control.

The [design experiment](src/io_rf/design.odin) searches 90 to 110 percent of the original length at one selected frequency with fixed centre and radius. It uses a local unimodal assumption, exports a reloadable candidate, reruns the whole original band with three meshes and samples 64 uniform length perturbations within plus or minus 0.5 percent using seed 285. These choices make a repeatable teaching case. They are not a manufacturing distribution or a global optimization guarantee. The design report distinguishes the training frequency and the finer validation mesh.

## 8. DC finite-volume reductions

The bar and the coax are independent controls. They use the static conservation equation div(material * grad(V)) = 0 in symmetry-reduced coordinates. Prescribe 1 V on one boundary and 0 V on the other. The sides of the bar are insulating. A face with conductance g transports g*(Vleft-Vright). A constant flux through every face implies a total resistance equal to the sum of 1/g. Integrating the drops and normalizing at the ends solves the one-dimensional finite-volume chain directly.

```text
Bar face g = sigma*A/dx
R = length/(sigma*A)
Coax face g per metre = 2*pi*r_mid*epsilon/dr
C' = 2*pi*epsilon/ln(b/a)
E_radial = (Vinner-Vouter)/dr
B_azimuth = mu*I/(2*pi*r_mid)
L' = mu*ln(b/a)/(2*pi)
```

The coax has inner radius a and outer conductor at b. A 1 A inner current and its equal opposite return give the magnetic field by the integral Ampere law. Numerical integration of B across the annulus gives flux per length and hence external inductance. No vector potential gauge is needed for this particular reduction. Uniform bar conductance makes the discrete answer exact to roundoff. Radial integration has a visible quadrature error. Fringing, conductor interior flux, skin effect and arbitrary electrode shapes are excluded. There are no radio-frequency waves, gain or directivity in this mode.

## 9. Triangular conductors and scattering

Each triangular face records its three oriented vertices, area, unit normal and opposite-edge indices. An interior edge of length l joins two triangles. Their free vertices are opposite that edge. The RWG basis is plus l*(x-p)/(2*A) on one triangle and minus that expression using the other free vertex and area on the second. Its surface divergence is constant, plus or minus l/A. The integrated divergences cancel. Boundary edges carry no independent current across the rim. ASCII STL imports merge equal converted coordinates exactly, check winding, repeated triangles, degenerate area and non-manifold edges. A closed mesh also needs positive signed volume. The importer does not repair input or guarantee the absence of nonlocal self-intersections.

The electric-field operator uses the same weak potential derivation as the wire, now over physical triangle areas with R = abs(x-y). The unknown is scaled as eta0*J. On an open surface the solver uses EFIE. On a closed oriented PEC the combined equation blends 80 percent electric and 20 percent magnetic testing. The magnetic trace includes the exterior half-mass term and the principal-value magnetic field operator. Its right side is the tested n cross (eta0*Hincident). This blend reduces sensitivity to internal resonances of a pure closed-surface EFIE. Its accuracy also depends on the jump sign, normals, testing approximation and integration.

[Face-pair integration](src/mom_surface/quadrature.odin) uses geometry-dependent changes of variables.

- A coincident face pair has a hexagonal difference domain. Six sectors describe the displacement from a vertex to a point on the opposite edge. The overlap triangle shrinks by 1-u in each direction. The radial Jacobian supplies a factor u that cancels the 1/R singularity. A three-point rule integrates the remaining quadratic overlap products. The planar magnetic principal value vanishes locally and the half-mass jump is assembled separately.
- A shared edge uses two distances from the edge and the difference of coordinates along it. Splitting by the largest of the three variables produces a squared radial Jacobian. Both orders along the edge are integrated.
- A shared vertex uses two radial distances and two angular coordinates, split by which distance is larger. The vertex Jacobians damp the singularity.
- For disjoint panels the sphere benchmark uses a three-point rule on each triangle. Imported meshes and the open cylinder also bisect long edges when the centres are close. Maximum recursion depth is finite. Very close or extremely slender panels require independent refinement.

In the sphere benchmark the plane wave travels in +z with E along x. The co-polar backscatter projects the solved current on x with the return-direction phase. For unit incident field, sigma = 4*pi*abs(r*Eback)^2. The sphere study divides by pi*a^2. The independent analytic path uses x = k*a, spherical Bessel j_n and Hankel h_n = j_n - j*y_n. Its regular solution uses a convergent series, and the irregular solution uses a recurrence.

```text
A_n = derivative(x*j_n(x)) / derivative(x*h_n(x))
B_n = j_n(x) / h_n(x)
sigma/(pi*a^2) = abs(sum((-1)^n*(2*n+1)*(A_n-B_n)))^2 / x^2
```

Twenty-eight terms cover the tested interval. The tests include the small-sphere limit 9*x^4 and the first peak. The full comparison uses sqrt(sum((computed-reference)^2)/sum(reference^2)) over 18 ratios with extra points near the peak. The last mesh achieved 1.020% globally. Individual errors can be larger. A globally normalized discrete metric cannot certify every point or angle.

For a finite-conductivity imported sheet, the weak electric field equation also includes (Z_surface/eta0) times the RWG mass matrix. The scaling follows from the unknown eta0*J. The [surface implementation](src/mom_surface/scatter.odin) projects an incident Jones vector along the fixed x and y axes for propagation in +z. The co-polar backscatter projection uses those same fixed lab axes with conjugate weights. Lab axes matter for a reversed propagation direction. The supplied PEC sphere benchmark keeps its own fixed excitation and CFIE reference. An imported conducting plate with a small residual only establishes that its discrete system was solved.

The open cylinder uses an ideal axial electric field distributed around the central ring. Testing integrates the RWG normal flux across that ring. Its voltage-current projection is reciprocal. The [cross-engine report](reports/compare/report.md) also uses the wire model and a PEC edge dipole in Yee cells. The surface and wire share a nominal radius. The Yee edge has a grid-dependent effective radius and a one-cell feed gap. Similar directivities coexist with different input reactances. This is a useful diagnostic of source and geometry sensitivity.

## 10. Yee time stepping

Maxwell's curl equations advance magnetic and electric fields at staggered times and positions. Electric samples lie on edges, magnetic samples at face centres. Storing Hs = eta0*H puts the two field arrays on comparable numerical scales. Differences of adjacent staggered samples approximate a curl at the location of the updated component.

```text
Hs(n+1/2) = Hs(n-1/2) - c0*dt*curl(E(n))
v = sigma*dt/(2*epsilon0)
E(n+1) = ((er-v)*E(n) + c0*dt*curl(Hs(n+1/2))) / (er+v)
dt_max = 1/(vmax*sqrt(1/dx^2 + 1/dy^2 + 1/dz^2))
```

The general grid uses a nonmagnetic medium. The source and material terms are applied to electric updates. PEC tangential samples are fixed to zero. The controls use a Courant safety factor of 0.95 in 3D. CFL stability leaves numerical phase dispersion, staircase geometry error and material fitting error. Arrays are separate by component with x contiguous. Staggered boundaries use padding. Uniform per-axis spacing is simple and auditable, but the smallest critical feature restricts the whole explicit grid.

The time-domain progression starts with a one-dimensional line, then a 2D TMz square PEC cavity and a full six-component 3D grid. The cavity trace uses the analytic frequency omega = c0*pi*sqrt(2) for unit side lengths. Starting with H zero half a step before the initial electric sample requires a half-step phase adjustment in the reference. The error dropped from 0.001743 to 0.000433 between 16 and 32 cells per side.

### Absorption, materials and monitors

A convolutional perfectly matched layer stretches spatial derivatives along the boundary normal. With kappa = 1 and positive dimensionless decay rates s and a, each affected derivative has an auxiliary history.

```text
b = exp(-s-a)
c = s*(b-1)/(s+a)
psi_new = b*psi_old + c*delta
modified_delta = delta + psi_new
```

The rates include the time step. Conductivity grading is cubic in normalized depth. The complex-frequency shift decreases with depth. Magnetic coefficients use a half-cell offset. In the interior the history contribution is zero. At an edge or corner the solver applies every affected direction separately. History arrays are compressed along their boundary-normal axis. This costs more memory and arithmetic than a local outgoing-wave boundary. It can absorb many different directions without estimating one wave direction at every boundary node.

The reflection check uses two domains. A longer line puts the reference end beyond the observation window. Their difference at a common plane isolates the returning field. Shifting that plane requires multiplication by exp(+j*2*k*distance). Multiple offset tests avoid hiding a sign error at an integer number of wavelengths. The oblique TMz control uses transverse cosine and sine modes with the staggered transverse difference 2*sin(ky*dy/2). Its three angles and selected frequency cover only those samples. A pulsed 3D box uses a source of zero time integral. An unbalanced point-current pulse can leave stationary charge, producing a persistent electric field after propagating energy has left.

The conductive update uses a centred trapezoidal loss term. A one-pole Debye line additionally evolves normalized polarization P/epsilon0. For a relaxation time tau and susceptibility step delta_er,

```text
a = (2*tau-dt)/(2*tau+dt)
b = delta_er*dt/(2*tau+dt)
p_new = a*p_old + b*(E_old+E_new)
er(omega) = er_infinity + delta_er/(1+j*omega*tau)
```

Substitute p_new into the displacement update and solve the local scalar equation for E_new. The tests compare the discrete response and a reflected wave with the analytic complex material. The full 3D cases currently use nondispersive permittivity plus fixed conductivity. No fitted broadband material library is implied.

### Laminate loss and the metal boundary

The patch averages dielectric fill over each dual electric face. The [laminate table](MATERIALS.md) supplies a relative permittivity and loss tangent. A custom dielectric may also specify independent bulk conduction. Use sigma_eff = sigma_bulk + omega_ref*epsilon0*er*tan_delta in the trapezoidal update. This is inexpensive and passive. Its effective loss tangent decreases as 1/f. It cannot predict dispersion from a single data point.

Resolving a metal skin depth directly would impose very small spatial steps and a correspondingly small global time step. A [good conductor impedance boundary](https://doc.comsol.com/6.4/doc/com.comsol.help.rf/rf_ug_radio_frequency.07.069.html) replaces the interior. For a smooth thick conductor the local surface relationship is E_t = Z_surface*K. The [time-domain sheet](src/fdtd/conductor.odin) uses admittance Y(s) in Laplace frequency s. It converts the square root to an integral over decaying modes.

```text
Y(s) = sqrt(sigma/mu0)/sqrt(s)
     = sqrt(sigma/mu0)*(2/pi)*integral_0_to_infinity dx/(s+x^2)
x_m = sqrt(omega_ref)*exp((m-11.5)*du), m = 0 through 23, du = 0.72
pole_m = x_m^2
residue_m = sqrt(sigma/mu0)*(2/pi)*x_m*du
dK_m/dt + pole_m*K_m = residue_m*E_t
```

The positive residues and real decay rates give a passive rational approximation. The patch centres its quadrature at the geometric mean of the input band and the horn uses the middle monitor. This frequency sets the pole distribution independently of the substrate loss reference. Trapezoidal integration allows local elimination of the new field. Let E_free be the electric update without the sheet, h_n the normal spacing and drive the dielectric update multiplier.

```text
a_m = (2-dt*pole_m)/(2+dt*pole_m)
b_m = dt*residue_m/(2+dt*pole_m)
C = dt*drive/(epsilon0*h_n)
history = sum((1+a_m)*K_old_m/2)
E_avg = (E_old + E_free - C*history)/(2 + C*sum(b_m))
K_new_m = a_m*K_old_m + 2*b_m*E_avg
E_new = 2*E_avg - E_old
```

Only affected tangential edges store the 24 histories. A worker owns the entire row including its sheet corrections. The 1 GHz normal incidence control resolves the small departure from a perfect mirror, 1 + Gamma = 2*Z_surface/(eta0 + 2*Z_surface), for an isolated shunt sheet in air. The two-sided numerical sheet approximates the net current. It does not resolve separate field profiles through both foil faces. A four-skin-depth minimum excludes thin films. Curvature, corners and a very broad operating band need additional checks. On horns the model covers the inner axial walls and exposed aperture-mode flange. Risers and outside faces retain PEC, as does the image plane of the exterior calculation. The modal reference remains the ideal discrete guide.

### Field monitors

Monitors sum samples multiplied by exp(-j*omega*t). Time offsets for H and spatial differences are corrected before forming waves. Direct monitors are efficient for a few frequencies or a few locations. The in-place radix-two FFT uses bit reversal and butterfly stages for whole uniformly sampled series. Tests compare a sinusoid and an inverse round trip. A 25 ns record has a characteristic resolution scale of 40 MHz. Evaluating its transform every 2 MHz samples that transform more densely. It does not supply independent 2 MHz resolution. The change with record length is important evidence in the patch study.

### Guide, lumped port and radiation

For a vacuum rectangular guide of broad dimension a and TE10 mode,

```text
fc = c0/(2*a)
q = sqrt(1-(fc/f)^2)
beta = 2*pi*f*q/c0
lambda_g = c0/(f*q)
Z_TE = eta0/q
S21_ideal = exp(-j*beta*L)
```

The guide is 0.8636 by 0.4318 mm. A sine-profile electric sheet launches the mode. Projection integrates Ey and negative Hx against the transverse sine over the section. Averaging the two neighbouring magnetic samples introduces cos(beta*dz/2), which is removed using the analytic modal beta. Forward and backward waves are proportional to E + Z_TE*H and E - Z_TE*H. Two planes 2 mm apart determine S21. A third, another 1 mm downstream, supplies an additional phase estimate. The phase branch is selected near the analytical solution. This check is partly dependent on the analytical collocation correction. It is also an actual time-marched 3D transmission experiment. The [nine rows](reports/guide/convergence.csv) record measured complex quantities and errors.

The patch and Yee dipole use a 50 ohm Thevenin generator. Define voltage as minus the electric line integral across the gap. A common current passes through all cells in the source column. First compute a free electric update. A current I changes the gap voltage by K*I, with K obtained from the cell area, gap length and dielectric time coefficient. Enforcing the source relation at the half time gives

```text
I = (Vsource - (Vold+Vfree)/2)/(R0+K/2)
Vnew = Vfree + K*I
```

This treats source resistance implicitly and records voltage and current at their own times. The chosen port has finite transverse cell area. Its effective inductance and fringing fields depend on the mesh. The 1.524 mm patch substrate uses an independently configurable number of z cells. Tangential dielectric samples at the boundary have a half-volume correction. The metal sheets occupy grid edges. The [new study](reports/refinement/README.md) includes one, two and three cells across the substrate across the control and parameterized runs. It varies lateral spacing, width, CPML thickness and the boundary method separately. The physical buffer is rounded up to whole cells on each axis. The square feeding area distributes current according to the intersection of each dual face with that area. The measured voltage is the same weighted sum of edge voltages. This makes the implicit source coefficient proportional to the sum of squared weights, and sums power consistently. A zero width uses linear deposition in x and y. It preserves the feed centroid even when it is off grid. The first-order Mur option uses the previous tangential field one cell inside plus (S-1)/(S+1) times the difference between the new interior and old boundary values. S = c0*dt/h for the boundary-normal spacing. Two incident faces at a common edge contribute averaged predictions. This option is useful as a sensitivity control and can produce large spurious reflections at oblique incidence.

For a closed Huygens surface enclosing the sources in homogeneous air, equivalent electric and magnetic sheet currents are n cross H and -n cross E. The monitor collocates both tangential components at each face centre. It saves four complex sums per panel per monitored frequency. With Je and Jm denoting the phase-weighted integrals of eta0 times the electric current and the magnetic current, the far field is proportional to

```text
Je - direction*(direction dot Je) - direction cross Jm
```

The projected intensity is integrated over solid angle to normalize directivity. The patch and edge dipole use a closed box inside CPML with the absorbing cells excluded. The box helper rejects contact with the absorber. The caller must also ensure the box lies in the homogeneous exterior. The faster horn mode uses the two fields at the aperture alone. Its pattern leaves out exterior wall radiation. The exterior mode records sides and top on an air box above an ideal infinite PEC flange. The z reflection matrix R negates the z component of a vector. It maps E to -R*E, H to R*H and the surface normal to R*n. Using these images closes the integration surface without introducing an artificial bottom across the driven waveguide. Only the upper half-space radiates, so its physical radiated power is half the mirrored integral. The centered geometry and TE10 excitation make the power even in x and y, and the mirror pair makes it even in z. The high-order quadrature exploits all three symmetries with the correct half-weights on the coordinate planes. An independent full-sphere sum tests the reduction. Use of these symmetries requires this centred, single-mode geometry. The displayed horn widths double the first positive half-power crossing under the nominal symmetry assumption. They can be misleading on a coarse distorted pattern.

The horn reference is a pyramidal WR3.4 transition. The broad x opening is 4.46 mm, the y opening 3.36 mm, and the flare length 9.45 mm. The ideal PEC walls are stepped onto the grid. The horn uses the numerical dispersion of its own uniform launch section for modal impedance, collocation and reference-plane shifting. The separate empty-guide test retains the continuum reference.

```text
s = sin(omega*dt/2)
q = sqrt(s^2 - (c0*dt/dx * sin(pi*dx/(2*a)))^2)
beta_grid = 2/dz * asin(q*dz/(c0*dt))
Z_grid = eta0*s/q
Gamma_throat = Gamma_probe * exp(+j*2*beta_grid*distance)
```

Two distinct sections are projected and de-embedded separately. The difference is a consistency check on launch and projection. It does not bound the staircase error in the flare. The horn wall has a fixed nominal physical thickness, rounded in grid cells. For the patch, tangential H is averaged at the cell face centre on each side and the sheet current is n cross (H_above-H_below). For the horn use the inward-facing normal and the interior tangential H alone on the axial walls, omitting the transverse staircase risers. Dividing by the monitored voltage or the incident modal electric field removes the arbitrary Fourier sum scale. The displayed normalizations are 1 V port voltage for the patch and 1 V/m peak incident field at the throat for the horn. The exact launcher, wall material, flange and tolerances remain uncertain. The earlier [four grids](reports/earlier/horn/report.md) and [20-cell run](reports/earlier/horn_fine/report.md) differed by nearly 12 dB at 235 GHz. The [current 20, 24 and 28 cell results](reports/refinement/README.md) use the new modal treatment. At 250 GHz, 24 to 28 cells still change return loss by 2.18 dB. A weak reflected field is particularly sensitive to geometric and phase error. Matching the published band-wide lower bound at three isolated points cannot establish convergence over the band.

## 11. Performance, resource limits and recovery

All estimates use bytes and binary GiB. The default ceiling is min(88 GiB, 0.75*available_at_start). Missing host information activates a 2 GiB ceiling. Wire inputs may lower the limit. The limit applies per invocation. Separate processes do not share a reservation service. Running independent large invocations concurrently can overcommit the host.

- One dense complex N by N matrix takes 16*N^2 bytes. The dimensional estimate uses 40*N^2. The wire plan counts the operator and its factorization separately, then adds vector, geometry, cache, worker and output allowances. Products and sums are checked against unsigned overflow and the signed addressable size. An estimate never constructs the target operator.
- The generic Yee estimate reserves 48 bytes per cell for six fields and another 80 for coefficients and absorber storage. A monitor adds 64*points*frequencies bytes. Fixed experiments use explicit conservative caps. These estimates are planning limits. A changing host, allocation overhead and output buffers can change actual resident usage.
- The manifest distinguishes estimated bytes, arena use and process peak resident memory read from Linux. Arena usage covers solver allocations, while RSS also includes runtime pages. Detailed duration boundaries differ across commands. Wire point time covers preparation through observation, with assembly and LU recorded separately. The run duration includes table export before final report publication.
- Matrix assembly partitions whole rows and reuses a read-only kernel table. The order of summation in one entry is identical across worker counts. A mask records logical CPUs sampled at the beginning and end of work blocks. This cannot identify every migration. The benchmark warms up each size and reports the median of three short trials. Dense LU throughput counts 8*N^3/3 real operations. Matrix bandwidth counts 16*N^2 bytes read per multiply and is a cache-sensitive estimate.
- Blocked LU factors panels, solves the top row of blocks, then updates trailing tiles. The explicit AVX2 matvec groups four complex products. The original generic build had a slower vector matvec. In the [native 0.2 benchmark](reports/qualification/v02/bench.txt) the vector path was faster for this size. The scalar implementation remains the reproducible baseline. Yee timing includes step barriers. The isolated CSV test separates formatting from a buffered write and close. It does not measure storage durability.
- Restarted left-Jacobi GMRES uses two passes of modified Gram-Schmidt and complex plane rotations. Every restart checks the original unpreconditioned residual. Full-pivot adaptive cross approximation recursively separates well-spaced index ranges on one uniform line. A pivot column and row form a rank-one update to the block residual. Near or unprofitable blocks stay dense. The experiment retains the original operator for setup and error checks. Storage reduction in the resulting blocks does not remove the quadratic setup cost.

### Worker scheduling and timing

The [worker pool](src/parallel/pool.odin) counts CPUs available through the Linux affinity mask, up to 24 for this target. The caller participates with up to 23 other workers. Each phase publishes an array of independent work, an atomic next-index counter and a chunk size. A worker that finishes early can claim another range. This helps the 285K's cores share unequal work. Fixed reduction order preserves reproducible sums. A stage barrier is mandatory wherever later operations read earlier results.

Assembly owns whole rows. On surfaces, a coloring step separates triangles that would write the same RWG rows. For systems with at least 128 unknowns and multiple workers, blocked LU distributes independent rows of the trailing matrix. The next pivot still depends on the preceding update. The field solver reuses a team across time levels. It distributes grid rows, surface samples and outgoing directions. Angular CSV rows are prepared in parallel and emitted in angle order. Parallel JPEG transforms produce blocks in fixed positions. Small jobs, heavily synchronized time steps, memory bandwidth, file writes and OS scheduling can all limit utilization. The benchmark includes cases where adding workers costs more than it saves.

```text
mean_busy_cpus = process_cpu_s / duration_s
cpu_capacity_percent = 100 * mean_busy_cpus / available_cpus
```

Linux process CPU time counts running threads. Sleeping and blocked time do not count. The assembly CPU mask identifies sampled logical CPUs and can include migrations. It cannot establish simultaneous utilization. The UI also spends time rasterizing and publishing results. Its elapsed interval includes that work. The wire manifest covers the solver through the point tables and the grid manifest covers the field solve. [Runtime measurements](reports/qualification/v03/README.md) keep these intervals explicit.

A batch checkpoint stores the code version, completed count and input bytes. A new point is committed after its manifest. A CANCEL marker is polled between jobs. An interrupted, uncommitted point can be recomputed. The T14 test stops after two of five points, refuses an incompatible case, resumes the matching case and compares each port CSV with an uninterrupted run. The checkpoint does not verify every output byte, protect against deliberate file modification or persist a partial matrix.

### Rebuilding an archive from source

The [report catalog](src/report_plan/plan.odin) lists inputs, output paths and generator options independently of the files on disk. A mesh sequence, illumination, field frequency, solver command and camera are all part of a recipe. Only the small case templates need to be kept. The driver creates temporary typed variants for the spiral polygons and exterior integration rules. Changing the number of wire chords changes the geometry. Changing the number of integration nodes changes the sampling used to normalize the radiation pattern. Rerunning the same unmodified case for either study would lose the comparison.

The [driver](cmd/regen_reports/main.odin) uses child processes with explicit argument arrays. Each solver gets an independent allocator lifetime, memory budget and process CPU clock. Sequential jobs avoid competing for all cores at once. The overhead is a fresh process for each job and a longer elapsed time for the complete batch. Studio snapshots use the headless renderer. Identical simulations published in two places reuse a completed result. The [final assessment](cmd/assess/main.odin) reads the new numerical fields.

Each job stages its files first. The driver checks the process exit status, expected nonempty files and absence of an incomplete marker before moving files into place. Publication is per file with manifests last. The entire tree is not an atomic transaction. A failure can leave completed jobs beside earlier results. The resume option is for an unchanged batch. The [auditor](cmd/check_reports/main.odin) requires all catalog files at the end of a full rebuild. The compact source check permits absent references only to known generated paths and reports their count.

Cleanup walks the same explicit output list, including both image suffixes. It preserves unrelated files. The archive retains the experimental notes, original benchmarks and results from superseded methods. A fresh manifest records the current binary, resource usage and numerical status. A successful file check certifies structure only.

## 12. Rendering and evidence

[The rasterizer](src/view/raster.odin) samples the far surface on a two-degree grid, projects it onto an orthonormal camera frame and fills triangles using barycentric interpolation and a depth buffer. Radius is proportional to field magnitude and colour follows intensity. An independent drawing colours the physical wire mesh by current magnitude. Four samples per output pixel reduce edge aliasing. The PNG writer uses a bounded three-byte prefix search and fixed Huffman DEFLATE codes. It emits checksums for both the stream and PNG chunks. The tests independently inflate the stream and parse the image with Odin core. SVG plots retain exact text and vector primitives.

The compile-time `RF_IMAGE_FORMAT` selection sets a single raster writer and suffix. The [JPEG encoder](src/view/jpeg.odin) writes baseline 8-bit sequential JFIF using the [T.81 syntax](https://www.w3.org/Graphics/JPEG/itu-t81.pdf). For each 8 by 8 block, convert RGB to centred YCbCr and apply a separable cosine transform in f64. Repeat the last available sample for a partial block. All three channels retain full spatial resolution for graph lines and text. Divide by the quality-dependent quantization table, round, and order by zigzag. Difference-code each channel's DC term and run-length code the remaining zeros. A histogram pass builds length-limited canonical Huffman codes. The ordered entropy stream inserts a zero byte after a value of 255.

JPEG saves disk space at the cost of quantization error and possible ringing. Quality 100 still involves rounding. Choose PNG for exact pixels. Neither image format is used as input to any physical calculation. Reload reconstructs the plot from complex CSV samples. [The conversion tool](cmd/convert_reports/main.odin) verifies shape and mean absolute RGB error through the Odin decoder before link replacement and original removal. An existing different JPEG blocks conversion.

RF Studio uses a 1440 by 900 base layout. The [screen transform](src/studio/screen.odin) expands the workspace for the window's aspect ratio and maps pointer positions back into the same logical coordinates. A size change takes effect when the client acknowledges the Wayland configuration. The new double buffer uses separate shared memory so the compositor can finish reading the previous frame. Headless exports use the base layout.

[The editor](src/studio/) owns persistent project data, undo and redo snapshots, a worker-owned result arena and a short-lived arena per frame. The solver thread coordinates the worker pool and applies the port source between field stages. Atomic progress and cancellation do not expose live simulation arrays to the renderer. The UI joins the job before using its output. Any edit clears the current result. The preview displays only completed numerical fields.

Text comes from installed system TrueType files. The Odin reader resolves printable ASCII through a format-4 character map, reads horizontal metrics and glyph offsets, reconstructs the quadratic contours of simple glyphs, then caches coverage masks. Eight scan lines per pixel integrate the filled intervals. The approach avoids an external graphics or font library. It does not provide complex scripts, shaping or arbitrary font file support. The [editor guide](STUDIO.md) covers controls and rendering options.

The full-sphere export stores complex polar components normalized so abs(Ftheta)^2 + abs(Fphi)^2 equals directivity. The two circular projections are (Ftheta + j*Fphi)/sqrt(2) and (Ftheta - j*Fphi)/sqrt(2). The first is labelled RHCP for exp(+jwt) viewed along the outgoing wave. Reversing the observation direction reverses the sense. With S0 equal to total component power, S1 the power difference, S2 = 2*Re(Ftheta*conj(Fphi)), S3 = 2*Im(Ftheta*conj(Fphi)), the axial ratio is (S0 + hypot(S1,S2))/abs(S3). Ellipticity is 0.5*asin(S3/S0) and tilt is 0.5*atan2(S2,S1). Exact linear polarization has no finite axial ratio. Circular polarization has no unique tilt. The CSV omits undefined numbers. The coarse display-map integral is a diagnostic separate from the higher-order solver quadrature. Wire maps use three-degree samples and FDTD maps five degrees. Only the original standalone wire renderer uses two-degree samples.

### Linear, circular and elliptical analysis

The [polarization analyzer](src/post/polarization.odin) uses the transverse pair H = phi, V = -theta, so H cross V points along the outgoing wave. A direction at a pole uses its recorded azimuth. For a tilt t measured from H toward V and a major-to-minor amplitude ratio A >= 1, use

```text
major = (cos(t), sin(t))
minor = (-sin(t), cos(t))
q_right = (major - j*minor/A)/sqrt(1 + 1/A^2)
q_left  = (major + j*minor/A)/sqrt(1 + 1/A^2)
D_projected = abs(conj(q_H)*Fphi - conj(q_V)*Ftheta)^2
```

Pure H and V use (1,0) and (0,1). A = 1 gives the circular pair up to an irrelevant phase. H and V powers sum to total directivity, as do the circular powers. Opposite elliptical senses at the same tilt with A greater than one are generally nonorthogonal. Their powers should not be added as a partition of the total. The CSV's measured major-axis tilt uses theta toward phi, which differs from the control's H reference by 90 degrees modulo 180 degrees. A source vector specifies amplitudes and phases at ports. An analyzer projects a solved field at each angle. Only rerunning a source changes the currents.

The optional [Wayland preview](src/view/wayland.odin) uses Linux Unix-domain sockets, shared-memory file descriptors and two compositor buffers. See the [core protocol](https://wayland.app/protocols/wayland) and [xdg-shell](https://wayland.app/protocols/xdg-shell). Keyboard controls operate only on the preview state. The desktop connection was denied in the development sandbox. The packet builder, input state and CPU frame generation have tests. Compositor interaction, window lifecycle and desktop rendering still require an unrestricted desktop session.

Read [CAPABILITIES.md](CAPABILITIES.md) for per-case evidence and [PROGRESS.md](PROGRESS.md) for failures and continuation commands. Residuals, multiple meshes, independent calculations, published simulations and calibrated measurements answer different questions. The project has evidence for the first four in selected cases. A professional release still requires independent technical review, calibrated physical data, measurement uncertainty and a declared coverage interval for each method and metric.
