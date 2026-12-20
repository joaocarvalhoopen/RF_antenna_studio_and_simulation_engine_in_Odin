package main

import "core:testing"
import "../../src/base"
import rt "../../src/runtime_rf"

@(test)
cli_limits :: proc(t:^testing.T) {
	h:=rt.Host{available=100*rt.GIB}
	testing.expect(t,estimate([]string{"--mom","100000"},h).code==.Memory)
	testing.expect(t,estimate([]string{"--mom","18446744073709551616"},h).code==.Input)
	testing.expect(t,estimate([]string{"--fdtd","100,0,2"},h).code==.Input)
	testing.expect(t,estimate([]string{"--fdtd","20,30,40","--monitors","6,251"},h).code==.OK)
	testing.expect(t,estimate([]string{"--mom","1000","--max-ram-gib","0.01"},h).code==.Memory)
	testing.expect(t,dispatch([]string{"invalid"}).code==base.Code.Input)
}
