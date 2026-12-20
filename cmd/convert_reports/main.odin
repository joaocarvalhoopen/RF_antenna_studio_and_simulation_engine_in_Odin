package main

import "core:os"
import "core:mem/virtual"
import "core:bytes"
import "core:fmt"
import "core:strings"
import png "core:image/png"
import jpeg "core:image/jpeg"
import "../../src/view"
import par "../../src/parallel"

// Convert only locally generated RGB reports. Keep originals until every
// JPEG decodes and the caller explicitly requests link migration.
convert :: proc(path:string,workers:int)->(original,packed:int,error:f64) {
	arena:virtual.Arena
	defer virtual.arena_destroy(&arena)
	alloc:=virtual.arena_allocator(&arena)
	context.allocator=alloc
	context.temp_allocator=alloc
	data,e:=os.read_entire_file(path,alloc)
	if e!=nil {return}
	src,err:=png.load_from_bytes(data)
	if err!=nil || src.channels!=3 || src.depth!=8 {return}
	source:=bytes.buffer_to_bytes(&src.pixels)
	if len(source)!=3*src.width*src.height {return}
	pixels:=([^]view.Pixel)(raw_data(source))[:len(source)/3]
	encoded:=view.jpeg(pixels,src.width,src.height,view.JPEG_QUALITY,alloc,workers)
	if len(encoded)==0 {return}
	dst:=fmt.tprintf("%s.jpeg",strings.trim_suffix(path,".png"))
	if os.exists(dst) {
		old,read_err:=os.read_entire_file(dst,alloc)
		if read_err!=nil || string(old)!=string(encoded) {return}
	} else if os.write_entire_file(dst,encoded)!=nil {return}
	im,read_err:=jpeg.load_from_file(dst)
	if read_err!=nil || im.width!=src.width || im.height!=src.height || im.channels!=3 {return}
	rgb:=bytes.buffer_to_bytes(&im.pixels)
	for p,i in pixels {
		for x,j in p {error+=abs(f64(x)-f64(rgb[3*i+j]))}
	}
	error/=f64(len(rgb))
	if error>10 {return}
	return len(data),len(encoded),error
}

update_links :: proc(path:string)->bool {
	arena:virtual.Arena
	defer virtual.arena_destroy(&arena)
	alloc:=virtual.arena_allocator(&arena)
	raw,e:=os.read_entire_file(path,alloc)
	if e!=nil {return false}
	s:=string(raw)
	dir:=os.dir(path)
	if dir=="" {dir="."}
	b:=strings.builder_make(alloc)
	rest:=s
	for {
		head,sep,tail:=strings.partition(rest,"](")
		if sep=="" {fmt.sbprint(&b,rest);break}
		fmt.sbprintf(&b,"%s%s",head,sep)
		target,close,remaining:=strings.partition(tail,")")
		if close=="" {return false}
		if !strings.contains(target,"://") && strings.has_suffix(target,".png") {
			next:=fmt.tprintf("%s.jpeg",strings.trim_suffix(target,".png"))
			if os.exists(fmt.tprintf("%s/%s",dir,next)) {target=next}
		}
		fmt.sbprintf(&b,"%s)",target)
		rest=remaining
	}
	updated:=strings.to_string(b)
	if updated==s {return true}
	tmp:=fmt.tprintf("%s.tmp",path)
	return os.write_entire_file(tmp,updated)==nil && os.rename(tmp,path)==nil
}

main :: proc() {
	if len(os.args)>2 || len(os.args)==2 && os.args[1]!="--replace" {fmt.eprintln("Use --replace to migrate links and remove converted originals");os.exit(2)}
	workers:=par.available()
	files,docs:=make([dynamic]string,context.temp_allocator),make([dynamic]string,context.temp_allocator)
	w:=os.walker_create("reports")
	defer os.walker_destroy(&w)
	for item in os.walker_walk(&w) {
		if strings.has_suffix(item.fullpath,".png") {append(&files,strings.clone(item.fullpath,context.temp_allocator))}
		if strings.has_suffix(item.fullpath,".md") {append(&docs,strings.clone(item.fullpath,context.temp_allocator))}
	}
	if _,err:=os.walker_error(&w);err!=nil {os.exit(7)}
	before,after,larger:=0,0,0
	max_error:f64
	for path in files {
		n,m,err:=convert(path,workers)
		if n==0 {fmt.eprintln("Failed verification or conflicting output",path);os.exit(7)}
		if m>=n {larger+=1}
		max_error=max(max_error,err)
		before+=n
		after+=m
		fmt.printf("%s %d -> %d MAE %.4f\n",path,n,m,err)
	}
	fmt.printf("Verified %d RGB images. %d -> %d bytes, %d non-shrinking, worst per-image channel MAE %.4f/255\n",len(files),before,after,larger,max_error)
	if len(os.args)!=2 || len(files)==0 {return}
	append(&docs,"MATERIALS.md","README.md","STUDIO.md","HOW_ALL_IT_WORKS.md","PROGRESS.md","CAPABILITIES.md","references/README.md")
	for path in docs {
		if os.exists(path) && !update_links(path) {fmt.eprintln("Cannot update",path);os.exit(7)}
	}
	for path in files {
		if os.remove(path)!=nil {fmt.eprintln("Cannot remove",path);os.exit(7)}
	}
}
