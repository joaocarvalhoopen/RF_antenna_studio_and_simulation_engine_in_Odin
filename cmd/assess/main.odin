package main

// Offline evidence audit. No external solver, no reconstruction of measured
// phase and no substitution of historical results for a fresh solve.
import "core:fmt"
import "core:os"
import "core:strings"
import "core:math"
import "core:mem/virtual"
import io "../../src/io_rf"
import "../../src/base"
import "../../src/post"
import rt "../../src/runtime_rf"

load :: proc(id:string,memory:^virtual.Arena) -> post.Result {
	dir:=fmt.tprintf("reports/refinement/%s",id)
	p,err:=io.read_project(fmt.tprintf("%s/input.json",dir))
	if err.code!=.OK {fmt.eprintln(id,err);os.exit(int(base.Code.Missing_Reference))}
	plan:=io.prepare_project(&p,rt.host_info())
	if plan.issue.code==.Input {fmt.eprintln(id,plan.issue);os.exit(2)}
	r,e:=io.reload(&p,dir,virtual.arena_allocator(memory))
	if e.code!=.OK {fmt.eprintln(id,e);os.exit(int(e.code))}
	return r
}

minimum :: proc(s:[]post.Spectrum)->post.Spectrum {
	p:=s[0]
	for v in s {if base.magnitude(v.gamma)<base.magnitude(p.gamma) {p=v}}
	return p
}

compare :: proc(a,b:[]post.Spectrum)->(rms,peak:f64) {
	assert(len(a)==len(b) && len(a)>0)
	for v,i in a {
		assert(v.hz==b[i].hz)
		d:=base.magnitude(v.gamma-b[i].gamma)
		rms+=d*d
		peak=max(peak,d)
	}
	return math.sqrt(rms/f64(len(a))),peak
}

wire :: proc(id:string)->(z,g:complex128,d:f64) {
	path:=fmt.tprintf("reports/refinement/%s/convergence.csv",id)
	raw,e:=io.read_bounded(path,1<<20)
	if e.code!=.OK {fmt.eprintln(e);os.exit(6)}
	_,_,lines:=strings.partition(string(raw),"\n")
	for line in strings.split_lines_iterator(&lines) {
		v:[9]f64
		if io.numbers(line,v[:]) && v[0]==2.45e9 {
			return complex(v[4],v[5]),complex(v[6],v[7]),v[8]
		}
	}
	fmt.eprintln("No direct solve at 2.45 GHz in",id)
	os.exit(6)
}

main :: proc() {
	out:="reports/refinement"
	if len(os.args)==3 && os.args[1]=="--out" {out=os.args[2]}
	else if len(os.args)!=1 {fmt.eprintln("Expected --out DIR");os.exit(2)}
	if !os.is_file("reports/refinement/patch/input.json") {
		fmt.eprintln("Missing sensitivity studies. Run make regen_reports to build the inputs and comparisons.")
		os.exit(int(base.Code.Missing_Reference))
	}
	arena:virtual.Arena
	defer virtual.arena_destroy(&arena)
	b:=strings.builder_make()
	defer strings.builder_destroy(&b)
	fmt.sbprint(&b,`# Numerical sensitivity audit

Generated from saved numerical fields and current tables by the Odin assessment command. These are sample comparisons. See the [source ledger](../../references/README.md) for the limits of graph readings and the [study notes](NOTES.md) for geometry and solver assumptions.

## Patch

All local differences use complex reflection on the same 1001-point grid against the two-layer CPML case. The reference label is 2.406 GHz. The peak directivity comparison uses approximately 7 dBi read from the published plot. The RMS column compares two local runs. No measured complex RMS is available.

| Run | Minimum GHz | abs(S11) | Frequency difference | D at 2.406 GHz (dBi) | RMS vs baseline | Largest change |
|---|---:|---:|---:|---:|---:|---:|
`)
	patch:=load("patch",&arena)
	for id in ([6]string{"patch","patch_z3","patch_fine","patch_wide","patch_cpml16","patch_mur"}) {
		r:=load(id,&arena)
		p:=minimum(r.spectrum)
		rms,delta:=compare(r.spectrum,patch.spectrum)
		d:=base.db(r.maps[0].peak)
		err:=abs(p.hz/2.406e9-1)
		fmt.sbprintf(&b,"| [%s](%s/report.md) | %.6f | %.6g | %.4g%% | %.6f | %.6g | %.6g |\n",id,id,p.hz/1e9,base.magnitude(p.gamma),err*100,d,rms,delta)
		if id=="patch_fine" && (err>0.02 || abs(d-7)>0.5) {fmt.eprintln("T11 provisional graphic controls exceeded");os.exit(4)}
	}
	fmt.sbprint(&b,`
## Horn

The quantity compared is S11 referred to the throat using each grid's propagating TE10 reference. For each mesh the last two columns compare with the 20-cell aperture baseline. The relative return loss is displayed at three frequencies. Only the first and last are also on the published 10 GHz sampling grid.

| Run | RL 220 dB | RL 235 dB | RL 250 dB | D 220 dBi | D 250 dBi | RMS change | Largest change |
|---|---:|---:|---:|---:|---:|---:|---:|
`)
	horn:=load("horn_20",&arena)
	for id in ([9]string{"horn","horn_20","horn_fine","horn_28","horn_long","horn_thick","horn_exterior","horn_exterior64","horn_exterior112"}) {
		r:=load(id,&arena)
		rms,delta:=compare(r.spectrum,horn.spectrum)
		fmt.sbprintf(&b,"| [%s](%s/report.md)",id,id)
		for p in r.spectrum {fmt.sbprintf(&b," | %.5f",-base.db(base.abs2(p.gamma)))}
		fmt.sbprintf(&b," | %.5f | %.5f | %.6g | %.6g |\n",base.db(r.maps[0].peak),base.db(r.maps[2].peak),rms,delta)
	}
	fmt.sbprint(&b,`
## Spiral geometry

Each run uses two segments per chord. Differences compare each polygon against the preceding polygon of the same radius. Direct solves at 2.45 GHz are shown. The last three rows use the selected radius from the [search](../spiral_design/design.md).

| Outer radius mm | Chords per arm | R ohm | X ohm | S11 dB | D dBi | Relative Z change | Absolute S change |
|---:|---:|---:|---:|---:|---:|---:|---:|
`)
	for group in 0..<2 {
		radius:f64=group==0 ? 24 : 17.7984
		prev_z,prev_g:complex128
		for n in ([6]int{24,48,72,96,120,144}) {
			if group==1 && (n<72 || n>120) {continue}
			z,g,d:=wire(fmt.tprintf("%s_%d",group==0 ? "spiral" : "design",n))
			fmt.sbprintf(&b,"| %.7g | %d | %.8g | %.8g | %.6g | %.7g | ",radius,n,real(z),imag(z),base.db(base.abs2(g)),d)
			if prev_z==0 {fmt.sbprint(&b,"n/a | n/a |\n")}
			else {fmt.sbprintf(&b,"%.6g | %.6g |\n",base.magnitude((z-prev_z)/z),base.magnitude(g-prev_g))}
			prev_z,prev_g=z,g
		}
	}
	fmt.print(strings.to_string(b))
	if e:=io.save(out,"README.md",strings.to_string(b));e.code!=.OK {fmt.eprintln(e);os.exit(7)}
}
