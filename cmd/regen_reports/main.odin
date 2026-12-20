package main

import "core:fmt"
import "core:encoding/json"
import "core:mem/virtual"
import "core:os"
import "core:strings"
import io "../../src/io_rf"
import plan "../../src/report_plan"
import "../../src/view"

path :: proc(dir,name:string)->string {return fmt.tprintf("%s/%s",dir,name)}

// Only literal catalog paths are publishable or removable. Never traverse
// a link into an unrelated directory, even when a nested output is missing.
safe_parent :: proc(file:string)->bool {
	if !strings.has_prefix(file,"reports/") || strings.contains(file,"/../") {return false}
	dir:=os.dir(file)
	for dir!="" && dir!="." {
		info,err:=os.lstat(dir,context.temp_allocator)
		if err==nil && info.type!=.Directory {fmt.eprintln("Unsafe report directory",dir);return false}
		if dir=="reports" {return true}
		dir=os.dir(dir)
	}
	return false
}

ready :: proc(job:plan.Job,dir:string,verbose:bool)->bool {
	for name in job.files {
		file:=path(dir,name)
		info,err:=os.lstat(file,context.temp_allocator)
		if err!=nil || info.type!=.Regular || info.size<=0 {
			if verbose {fmt.eprintln("Missing or empty output",file)}
			return false
		}
	}
	return !os.exists(path(dir,"INCOMPLETE")) && !os.exists(path(dir,"solution/INCOMPLETE"))
}

inconclusive :: proc(job:plan.Job,dir:string,code:int)->bool {
	if !job.diagnostic || code!=4 {return false}
	raw,e:=os.read_entire_file(path(dir,"manifest.json"),context.temp_allocator)
	if e!=nil {return false}
	record:struct {run:struct {status:string}}
	if json.unmarshal(raw,&record,.JSON,context.temp_allocator)!=nil {return false}
	return record.run.status=="inconclusive, numerical criteria failed"
}

// Each invocation has a fresh output directory. In particular a failed
// convergence study cannot appear complete by leaving an old manifest.
execute :: proc(job:plan.Job,stage:string)->bool {
	if strings.has_prefix(job.command,"copy ") {
		src:=path("reports",strings.trim_prefix(job.command,"copy "))
		for name in job.files {
			if os.copy_file(path(stage,name),path(src,name))!=nil {fmt.eprintln("Copy failed",src,name);return false}
		}
		return true
	}

	args:=make([dynamic]string,context.temp_allocator)
	if job.command=="assess" {
		append(&args,"./rf-assess","--out",stage)
	} else {
		append(&args,"./rf")
		explicit_out:=false
		for arg in strings.fields(job.command,context.temp_allocator) {
			if arg=="%" {explicit_out=true;append(&args,stage)}
			else {append(&args,arg)}
		}
		if !explicit_out {append(&args,"--out",stage)}
		if job.chords!=0 || job.exterior_order!=0 {
			doc,e:=io.read_project(args[2])
			if e.code!=.OK {fmt.eprintln(args[2],e);return false}
			if job.chords!=0 && doc.kind==.Spiral {doc.spiral.chords_per_arm=job.chords}
			else if job.exterior_order!=0 && doc.kind==.Horn && doc.horn.exterior {doc.horn.exterior_order=job.exterior_order}
			else {return false}
			if io.save_input(stage,io.parameters(&doc)).code!=.OK {return false}
			args[2]=path(stage,"input.json")
		}
	}
	state,out,err,problem:=os.process_exec({command=args[:]},context.temp_allocator)
	if problem!=nil || !state.exited {fmt.eprintln("Process failed",problem,state);return false}
	if state.exit_code==0 {return true}
	if inconclusive(job,stage,state.exit_code) {
		fmt.println("  Inconclusive study. Numerical criteria failed as recorded in the report.")
		return true
	}
	fmt.eprintln(string(out),string(err),"exit",state.exit_code)
	return false
}

// A previous direct simulation can have left its replay guard in place.
// Retire only guards written by the simulator, after the replacement files
// and manifest have been published. An unrelated marker must survive.
finish_replay :: proc(job:plan.Job,dir:string)->bool {
	for name in job.files {
		if os.base(name)!="input.json" {continue}
		solution:=os.dir(path(dir,name))
		marker:=path(solution,"INCOMPLETE")
		if !os.exists(marker) {continue}
		data,e:=io.read_bounded(marker,128)
		if e.code!=.OK {return false}
		switch string(data) {
		case "Writing patch field data.","Writing horn field data.","Mesh study is incomplete.","Full-sphere export is incomplete.":
			if io.publish(solution).code!=.OK {return false}
		case:
			fmt.eprintln("Unrecognized replay marker",marker)
			return false
		}
	}
	return true
}

run :: proc(job:plan.Job,dir:string)->bool {
	stage,e:=os.make_directory_temp("reports",".regen-*",context.temp_allocator)
	if e!=nil {fmt.eprintln("Cannot create report staging directory",e);return false}
	defer os.remove_all(stage)
	if !execute(job,stage) || !ready(job,stage,true) {return false}
	// Publish only known files. Keep unrelated files, hand-written notes
	// and other projects in the same parent directory intact.
	for final in ([2]bool{false,true}) {
		for name in job.files {
			if strings.has_suffix(name,"manifest.json")!=final {continue}
			dst:=path(dir,name)
			if (!os.is_dir(os.dir(dst)) && os.mkdir_all(os.dir(dst))!=nil) || os.rename(path(stage,name),dst)!=nil {
				fmt.eprintln("Cannot publish",dst)
				return false
			}
		}
	}
	return finish_replay(job,dir)
}

remove_outputs :: proc()->bool {
	// Inspect the whole allowlist first. A directory or symlink in place
	// of a known file must fail before any other output is removed.
	files:=make([dynamic]string,context.temp_allocator)
	for ext in ([2]string{".jpeg",".png"}) {
		for job in plan.catalog(ext) {
			dir:=path("reports",job.dir)
			for name in job.files {
				if ext==".png" && !strings.has_suffix(name,".png") {continue}
				file:=path(dir,name)
				if !safe_parent(file) {return false}
				if !os.exists(file) {continue}
				info,e:=os.lstat(file,context.temp_allocator)
				if e!=nil || info.type!=.Regular {
					fmt.eprintln("Refusing to remove a non-regular output",file)
					return false
				}
				append(&files,file)
			}
		}
	}
	for file in files {
		if os.remove(file)!=nil {fmt.eprintln("Cannot remove",file);return false}
	}
	// On Linux os.remove uses rmdir for directories and cannot remove a
	// nonempty one. Only try parents of files just removed by this command.
	for file in files {
		for dir:=os.dir(file);dir!="reports" && dir!="";dir=os.dir(dir) {
			if !os.is_dir(dir) || os.remove(dir)!=nil {break}
		}
	}
	fmt.printf("Removed %d generated files. Kept historical evidence, notes and user projects.\n",len(files))
	return true
}

main :: proc() {
	arena:virtual.Arena
	defer virtual.arena_destroy(&arena)
	context.allocator=virtual.arena_allocator(&arena)
	context.temp_allocator=context.allocator
	jobs:=plan.catalog(view.EXT)
	if len(os.args)==2 && os.args[1]=="--clean" {
		if !remove_outputs() {os.exit(7)}
		return
	}
	if len(os.args)==2 && os.args[1]=="--list" {
		for job in jobs {for file in job.files {fmt.printf("reports/%s/%s\n",job.dir,file)}}
		return
	}
	resume:=len(os.args)==2 && os.args[1]=="--resume"
	if len(os.args)>1 && !resume {fmt.eprintln("Expected --list, --clean or --resume");os.exit(2)}
	if !os.is_dir("reports") && os.mkdir_all("reports")!=nil {fmt.eprintln("Cannot create reports/");os.exit(7)}
	for job in jobs {
		for file in job.files {if !safe_parent(path(path("reports",job.dir),file)) {os.exit(7)}}
	}
	for job,i in jobs {
		scratch:virtual.Arena
		defer virtual.arena_destroy(&scratch)
		context.allocator=virtual.arena_allocator(&scratch)
		context.temp_allocator=context.allocator
		dir:=path("reports",job.dir)
		fmt.printf("[%d/%d] %s  %s",i+1,len(jobs),dir,job.command)
		if job.chords>0 {fmt.printf("  (%d chords per arm)",job.chords)}
		if job.exterior_order>0 {fmt.printf("  (%d polar nodes)",job.exterior_order)}
		fmt.println()
		if resume && job.command!="assess" && !strings.has_prefix(job.command,"copy ") && ready(job,dir,false) {fmt.println("  Reusing complete output");continue}
		if !run(job,dir) {fmt.eprintln("Report generation stopped at",dir);os.exit(1)}
	}
}
