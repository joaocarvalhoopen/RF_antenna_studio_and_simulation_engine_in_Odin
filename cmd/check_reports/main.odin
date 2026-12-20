package main

import "core:os"
import "core:strings"
import "core:fmt"
import "core:encoding/json"
import "core:encoding/xml"
import "core:mem/virtual"
import png_reader "core:image/png"
import jpeg_reader "core:image/jpeg"
import io "../../src/io_rf"
import plan "../../src/report_plan"
import "../../src/view"

Audit :: struct {
	root:string,
	complete:bool,
	// Absolute paths of the outputs declared by the build. Documentation
	// uses JPEG names by default, including in the compact source tree.
	outputs:map[string]bool,
	links,deferred:int,
}

link :: proc(a:^Audit,doc,file:string)->bool {
	dir:=os.dir(doc)
	if dir=="" {dir="."}
	if !os.is_absolute_path(dir) {dir=fmt.tprintf("%s/%s",a.root,dir)}
	dst,err:=os.clean_path(fmt.tprintf("%s/%s",dir,file),context.temp_allocator)
	if err!=nil {return false}
	if os.exists(dst) {a.links+=1;return true}
	for suffix in ([2]string{".jpeg",".png"}) {
		if strings.has_suffix(dst,suffix) {
			dst=fmt.tprintf("%s%s",strings.trim_suffix(dst,suffix),view.EXT)
			if a.outputs[dst] && os.is_file(dst) {a.links+=1;return true}
			break
		}
	}
	if !a.complete && a.outputs[dst] {
		a.deferred+=1
		return true
	}
	return false
}

check :: proc(path:string, audit:^Audit) -> bool {
	arena:virtual.Arena
	defer virtual.arena_destroy(&arena)
	context.allocator=virtual.arena_allocator(&arena)
	context.temp_allocator=context.allocator
	data,err:=os.read_entire_file(path,context.allocator)
	if err!=nil || len(data)==0 {return false}
	if strings.has_suffix(path,".png") {
		img,read_err:=png_reader.load_from_bytes(data)
		return read_err==nil && img.width>0 && img.height>0
	}
	if strings.has_suffix(path,".jpeg") || strings.has_suffix(path,".jpg") {
		img,read_err:=jpeg_reader.load_from_bytes(data)
		return read_err==nil && img.width>0 && img.height>0
	}
	s:=string(data)
	if strings.contains(s,"%!") || strings.has_suffix(path,".tmp") {return false}
	if strings.has_suffix(path,".svg") {
		doc,e:=xml.parse(data)
		return e==.None && doc!=nil
	}
	if strings.has_suffix(path,".json") {
		_,e:=json.parse(data,.JSON)
		return e==.None
	}
	if strings.has_suffix(path,".csv") {
		n,rows:=0,0
		for line in strings.split_lines_iterator(&s) {
			if len(line)==0 {continue}
			m:=strings.count(line,",")
			if rows==0 {n=m}
			if m!=n || strings.contains(line,"NaN") || strings.contains(line,"Inf") {return false}
			rows+=1
		}
		return n>0 && rows>1
	}
	if strings.has_suffix(path,".s1p") || strings.has_suffix(path,".s2p") {
		_,_,ok:=io.read_s(s,strings.has_suffix(path,".s1p") ? 1 : 2)
		return ok
	}
	if strings.has_suffix(path,".md") {
		for {
			_,sep,tail:=strings.partition(s,"](")
			if sep=="" {break}
			target,end,rest:=strings.partition(tail,")")
			if end=="" {return false}
			s=rest
			if strings.contains(target,"://") || strings.has_prefix(target,"#") {continue}
			file,_,_:=strings.partition(target,"#")
			if !link(audit,path,file) {
				fmt.eprintln("Broken local link",path,file)
				return false
			}
		}
	}
	return true
}

main :: proc() {
	root,e:=os.getwd(context.temp_allocator)
	if e!=nil {os.exit(7)}
	a:=Audit{root=root,complete=len(os.args)==2 && os.args[1]=="--complete",outputs=make(map[string]bool,context.temp_allocator)}
	if len(os.args)>1 && !a.complete {fmt.eprintln("Expected --complete");os.exit(2)}
	for job in plan.catalog(view.EXT) {
		for name in job.files {
			dest:=fmt.tprintf("%s/reports/%s/%s",root,job.dir,name)
			if a.outputs[dest] {fmt.eprintln("Duplicate report output",dest);os.exit(1)}
			a.outputs[dest]=true
			if a.complete && !os.is_file(dest) {fmt.eprintln("Missing report output",dest);os.exit(1)}
		}
	}
	files:=0
	for path in ([7]string{"STUDIO.md","MATERIALS.md","README.md","HOW_ALL_IT_WORKS.md","PROGRESS.md","CAPABILITIES.md","references/README.md"}) {
		if !check(path,&a) {fmt.eprintln("Failed",path);os.exit(1)}
		files+=1
	}
	// A full build checks its own output set. A user project or a private
	// staging directory from an interrupted run cannot invalidate the build.
	if a.complete {
		for dest in a.outputs {
			if !check(dest,&a) {fmt.eprintln("Failed",dest);os.exit(1)}
			files+=1
		}
		fmt.printf("Verified %d catalog outputs and %d local links. This checks output structure only.\n",len(a.outputs),a.links)
		return
	}
	w:=os.walker_create("reports")
	defer os.walker_destroy(&w)
	for info in os.walker_walk(&w) {
		if os.is_dir(info.fullpath) || strings.contains(info.fullpath,"/reports/.regen-") {continue}
		if !check(info.fullpath,&a) {fmt.eprintln("Failed",info.fullpath);os.exit(1)}
		files+=1
	}
	if _,err:=os.walker_error(&w); err!=nil {fmt.eprintln(err);os.exit(1)}
	if a.deferred>0 {fmt.printf("%d links refer to unbuilt outputs in the report catalog. Run make regen_reports to populate them.\n",a.deferred)}
	fmt.printf("Checked %d files and %d local links. This checks output structure only.\n",files,a.links)
}
