package main

import "core:fmt"
import "core:os"
import "core:strings"
import "core:testing"
import plan "../../src/report_plan"

@(test)
catalog_ownership :: proc(t:^testing.T) {
	jpeg:=plan.catalog(".jpeg")
	png:=plan.catalog(".png")
	testing.expect(t,len(jpeg)==len(png))
	seen:=make(map[string]bool,context.temp_allocator)
	for job,i in jpeg {
		testing.expect(t,len(job.files)>0 && len(job.files)==len(png[i].files))
		testing.expect(t,job.dir==png[i].dir && job.command==png[i].command)
		if job.diagnostic {testing.expect(t,strings.has_prefix(job.command,"converge "))}
		for file,j in job.files {
			dest:=path(job.dir,file)
			testing.expect(t,!seen[dest] && !strings.contains(dest,"..") && !os.is_absolute_path(dest))
			testing.expect(t,!strings.has_prefix(dest,"work/") && !strings.has_prefix(dest,"qualification/"))
			if strings.has_prefix(job.command,"copy ") {
				testing.expect(t,seen[path(strings.trim_prefix(job.command,"copy "),file)])
			}
			seen[dest]=true
			expected:=file
			if strings.has_suffix(file,".jpeg") {
				expected=fmt.tprintf("%s.png",strings.trim_suffix(file,".jpeg"))
			}
			testing.expect(t,png[i].files[j]==expected)
		}
	}
	for name in ([5]string{"studio/README.md","materials/README.md","polarization/README.md","refinement/NOTES.md","earlier/patch/report.md"}) {
		testing.expect(t,!seen[name])
	}
	testing.expect(t,seen["dipole/ports.csv"] && seen["refinement/README.md"] && seen["studio/views/geometry.jpeg"])
}

@(test)
require_complete_diagnostic :: proc(t:^testing.T) {
	dir,e:=os.make_directory_temp("/tmp","rf-catalog-*",context.temp_allocator)
	if e!=nil {testing.expect(t,false);return}
	defer os.remove_all(dir)
	job:=plan.Job{diagnostic=true,files=[]string{"manifest.json","convergence.csv"}}
	testing.expect(t,!ready(job,dir,false) && !inconclusive(job,dir,4))
	manifest:=path(dir,"manifest.json")
	fail:=`{"run":{"status":"inconclusive, numerical criteria failed"}}`
	testing.expect(t,os.write_entire_file(manifest,transmute([]byte)fail)==nil)
	testing.expect(t,!ready(job,dir,false))
	testing.expect(t,inconclusive(job,dir,4) && !inconclusive(job,dir,7))
	job.diagnostic=false
	testing.expect(t,!inconclusive(job,dir,4))
	job.diagnostic=true
	wrong:=`{"status":"inconclusive, numerical criteria failed","run":{"status":"other"}}`
	testing.expect(t,os.write_entire_file(manifest,transmute([]byte)wrong)==nil && !inconclusive(job,dir,4))
	sample:="x,y\n1,2\n"
	testing.expect(t,os.write_entire_file(path(dir,"convergence.csv"),transmute([]byte)sample)==nil && ready(job,dir,false))
	testing.expect(t,os.write_entire_file(path(dir,"INCOMPLETE"),transmute([]byte)sample)==nil && !ready(job,dir,false))
}

@(test)
replay_marker_ownership :: proc(t:^testing.T) {
	dir,e:=os.make_directory_temp("/tmp","rf-replay-marker-*",context.temp_allocator)
	if e!=nil {testing.expect(t,false);return}
	defer os.remove_all(dir)
	file:=path(dir,"INCOMPLETE")
	marker:="Full-sphere export is incomplete."
	testing.expect(t,os.write_entire_file(file,transmute([]byte)marker)==nil)
	other:=plan.Job{files=[]string{"studio.jpeg"}}
	testing.expect(t,finish_replay(other,dir) && os.is_file(file))
	full:=plan.Job{files=[]string{"input.json","manifest.json"}}
	testing.expect(t,finish_replay(full,dir) && !os.exists(file))
}
