package main

import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import "../../src/base"
import io "../../src/io_rf"
import "../../src/verification"
import "../../src/studio"
import "../../src/view"
import rt "../../src/runtime_rf"

usage :: proc() {
	fmt.println(`rf version
rf demo halfwave|hertzian --out DIR
rf studio [FILE] [--fullscreen] [--results DIR | --solve | --study] [--index N] [--threads all|N] [--view NAME] [--handles] [--db] [--snapshot | --export] [--out DIR]
  [--drive horizontal|vertical|rhcp|lhcp|rhep|lhep] [--metric total|horizontal|vertical|rhcp|lhcp|rhep|lhep|theta|phi|axial] [--axis-ratio R --tilt DEG] [--azimuth DEG --elevation DEG --zoom SCALE]
rf simulate ANTENNA.json --out DIR
rf horn --out DIR [--fine]
rf patch --out DIR
rf guide --out DIR
rf scatter FILE.stl --unit mm --hz F --out DIR [--metal NAME --conductivity S/m --polarization NAME --axis-ratio R --tilt DEG]
rf compare --out DIR
rf sphere --out DIR
rf low CASE.json --out DIR
rf static CASE.json --out DIR
rf validate CASE.json
rf estimate CASE.json
rf batch CASE.json --out DIR [--resume]
rf probe CASE.json --point x,y,z --out DIR
rf design CASE.json --index 2 --out DIR
rf window CASE.json [--smoke]
rf render CASE.json --index 0 --out DIR [--metric NAME --axis-ratio R --tilt DEG] [--azimuth DEG --elevation DEG]
rf run CASE.json --out DIR
rf sweep CASE.json --out DIR
rf converge CASE.json --segments 32,64,128 [--out DIR]
rf bench --threads 1,4,8,12,16,24
rf verify --suite fast|reference
rf estimate --mom N [--max-ram-gib GiB]
rf estimate --fdtd X,Y,Z [--monitors points,frequencies] [--max-ram-gib GiB]`)
}

dimensions :: proc(s: string, dst: []u64) -> bool {
	rest := s
	for &d, i in dst {
		a, sep, b := strings.partition(rest,",")
		if len(a)==0 || (sep=="") != (i==len(dst)-1) {return false}
		for c in a {if c<'0' || c>'9' {return false}}
		x, ok := strconv.parse_u64(a,10)
		if !ok || x==0 {return false}
		d = x
		rest = b
	}
	return true
}

estimate :: proc(args: []string, h: rt.Host) -> base.Issue {
	bad := base.invalid("estimate","expected positive dimensions and an optional RAM limit","run rf help")
	if len(args)<2 || len(args)%2 != 0 {return bad}
	d: [3]u64
	m: [2]u64
	cap := rt.DEFAULT_CAP
	for i:=2; i<len(args); i+=2 {
		switch args[i] {
		case "--max-ram-gib":
			x, ok := strconv.parse_f64(args[i+1])
			if !ok || !base.finite(x) || x < 1/f64(rt.GIB) || x>88 {return bad}
			cap = u64(x*f64(rt.GIB))
		case "--monitors":
			if args[0]!="--fdtd" || !dimensions(args[i+1],m[:]) {return bad}
		case: return bad
		}
	}
	limit := rt.budget(h.available,cap)
	p: rt.Plan
	switch args[0] {
	case "--mom":
		if !dimensions(args[1],d[:1]) {return bad}
		fmt.printf("Provisional dense MoM, N = %d\n",d[0])
		p = rt.dense(d[0],limit)
	case "--fdtd":
		if !dimensions(args[1],d[:]) {return bad}
		fmt.printf("Provisional Yee grid %v, monitors %v\n",d,m)
		p = rt.grid(d[0],d[1],d[2],limit,m[0],m[1])
	case: return bad
	}
	rt.describe(p)
	return p.issue
}

dispatch :: proc(args: []string) -> base.Issue {
	h := rt.host_info()
	if h.available==0 {fmt.eprintln("Memory probe unavailable. Using a 2 GiB ceiling.")}
	if len(args)==0 {usage(); return {}}
	switch args[0] {
	case "help", "--help": usage(); return {}
	case "version":
		fmt.printf("rf %s, Odin %s, %v/%v, debug=%v\n",base.VERSION, ODIN_VERSION,ODIN_OS,ODIN_ARCH,ODIN_DEBUG)
		fmt.printf("%s, %d logical CPUs, AVX2=%v\n",h.cpu,h.cpus,h.avx2)
		fmt.printf("Allowed CPUs %d, raster output %s\n",rt.available_threads(),view.IMAGE_FORMAT)
		fmt.printf("Physical %.3f GiB, available %.3f GiB, budget %.3f GiB\n",f64(h.total)/f64(rt.GIB),f64(h.available)/f64(rt.GIB),f64(rt.budget(h.available))/f64(rt.GIB))
		return {}
	case "studio": return studio.command(args[1:],h)
	case "simulate":
		if len(args)==4 && args[2]=="--out" && args[3]!="" {return io.custom(args[1],args[3],h)}
	case "horn":
		if len(args)==4 && args[1]=="--fine" && args[2]=="--out" {return io.horn(h,args[3],true)}
		if (len(args)==3 || len(args)==4 && args[3]=="--fine") && args[1]=="--out" {return io.horn(h,args[2],len(args)==4)}
	case "patch":
		if len(args)==3 && args[1]=="--out" {return io.patch(h,args[2])}
	case "guide":
		if len(args)==3 && args[1]=="--out" {return io.guide(h,args[2])}
	case "scatter": return io.scatter(args,h)
	case "compare":
		if len(args)==3 && args[1]=="--out" {return io.compare(h,args[2])}
	case "sphere":
		if len(args)==3 && args[1]=="--out" {return io.sphere(h,args[2])}
	case "low":
		if len(args)==4 && args[2]=="--out" {return io.low(args[1],args[3],h)}
	case "static":
		if len(args)==4 && args[2]=="--out" {return io.static_case(args[1],args[3],h)}
	case "demo":
		if len(args)==4 && args[2]=="--out" && args[3]!="" {
			if args[1]=="halfwave" {return io.demo(.Halfwave,args[3],h)}
			if args[1]=="hertzian" {return io.demo(.Hertzian,args[3],h)}
		}
		return base.invalid("demo","invalid arguments","use rf demo halfwave --out DIR")
	case "batch":
		if (len(args)==4 || len(args)==5 && args[4]=="--resume") && args[2]=="--out" {return io.batch(args[1],args[3],h,len(args)==5)}
	case "bench":
		if len(args)==3 && args[1]=="--threads" {
			parts := strings.split(args[2],",",context.temp_allocator)
			counts := make([]int,len(parts),context.temp_allocator)
			for s,i in parts {
				x,ok := strconv.parse_int(s,10)
				if !ok || x<1 || x>24 {return base.invalid("threads","invalid count","use 1 through 24")}
				counts[i]=x
			}
			if rt.budget(h.available)<128<<20 {return {.Memory,"bench","budget below 128 MiB","free memory"}}
			if !verification.bench(counts,h.avx2) {return {.Numerical,"bench","reference mismatch","inspect scalar path"}}
			fmt.printf("Process peak RSS %d B\n",rt.peak_rss())
			return {}
		}
	case "verify":
		if len(args)==3 && args[1]=="--suite" {return verification.verify(args[2])}
	case "estimate","window","probe","design","render","run","sweep","converge","validate":
		if args[0]=="estimate" && len(args)!=2 {return estimate(args[1:],h)}
		if len(args)>=2 {return job(args,h)}
	}
	return base.invalid("command","unknown command","run rf help")
}

main :: proc() {
	issue := dispatch(os.args[1:])
	if issue.code != .OK {
		fmt.eprintf("%v [%s] %s. %s.\n",issue.code,issue.field,issue.reason,issue.remedy)
		os.exit(int(issue.code))
	}
}

job :: proc(args: []string,h: rt.Host) -> base.Issue {
	p,e:=io.read_project(args[1])
	if e.code!=.OK {return e}
	plan:=io.prepare_project(&p,h)
	if plan.issue.code==.Input {return plan.issue}
	if p.kind==.Patch || p.kind==.Horn {
		switch args[0] {
		case "validate":
			if len(args)==2 {fmt.println("Valid",p.kind,"input for the Yee solver.");return {}}
		case "estimate":
			rt.describe(plan)
			return plan.issue
		case "run":
			if len(args)==4 && args[2]=="--out" {return io.custom(args[1],args[3],h)}
		case "render","window":
			if args[0]=="window" {return studio.command(args[1:],h)}
			return base.invalid("render","grid fields must be solved or reopened","use rf studio --results DIR --view radiation --snapshot")
		}
		return base.invalid("command","unsupported grid request","use validate, estimate, run or studio")
	}
	c:=p.wire
	switch args[0] {
	case "validate":
		if len(args)==2 {
			fmt.println("Valid input",c.case_id,"for vacuum wire EFIE. Frequencies",c.frequencies_hz)
			return {}
		}
	case "estimate":
		p := io.inventory(c,h)
		rt.describe(p)
		return p.issue
	case "window":
		if len(args)==2 || len(args)==3 && args[2]=="--smoke" {return io.window(c,h,len(args)==3)}
	case "probe": return io.probe(c,h,args[2:])
	case "design":
		if p.kind==.Spiral {return io.design_spiral(p.spiral,h,args[2:])}
		return io.design(c,h,args[2:])
	case "render": return io.render(c,h,args[2:])
	case "sweep":
		if len(args)==4 && args[2]=="--out" && args[3]!="" {return io.sweep(c,h,args[3])}
	case "run":
		if len(args)==4 && args[2]=="--out" && args[3]!="" {return io.run_case(c,h,args[3],nil)}
	case "converge":
		out := fmt.tprintf("reports/%s_convergence",c.case_id)
		if len(args)==6 && args[4]=="--out" && args[5]!="" {out=args[5]} else if len(args)!=4 {
			return base.invalid("converge","missing refinement levels or invalid path","use --segments 32,64,128 [--out DIR]")
		}
		d: [3]u64
		if args[2]=="--segments" && dimensions(args[3],d[:]) {
			return io.run_case(c,h,out,[]int{int(d[0]),int(d[1]),int(d[2])})
		}
	}
	return base.invalid("arguments","invalid options","run rf help")
}
