-- The listener with the shared notices of the embedded LibThatThat, not a stand-in.
local ct=...
ct.test("shared notices: from another addon into the history",{failOnError=true},function(ctx)
  local lib=LibStub("LibThatThat-1.0"); local S,I=ctx.ns.Store,ctx.ns.Interest
  ctx.ok(lib.ObserveNotices,"bus is there"); ctx.advance(25); ctx.ns.Capture.Scan()
  local src=assert(lib.RegisterNotices("KeepThat",{title="Keep That",saved={},category="supplies"}))
  ctx.eq(src.Send({type="stock",title="Low on arrows",key="a"}),true,"sent"); ctx.advance(0.3)
  local function all() return (S.View({hidden=true})) end
  ctx.eq(#all(),1,"kept"); local e=all()[1].entry
  ctx.eq(e.addon,"KeepThat","addon"); ctx.eq(e.name,"Keep That","name"); ctx.eq(S.Category(e),"supplies","category"); ctx.eq(e.result,"shown","shown")
  src.Send({type="stock",title="Out of arrows",key="a"}); ctx.advance(0.3); ctx.eq(#all(),1,"replaced"); ctx.eq(all()[1].entry.title,"Out of arrows","new words")
  ctx.advance(20); ctx.eq(all()[1].entry.result,"shown","after it ended")
  src.Send({type="x",title="For another",origin={id="SellThat",title="Sell That"},urgency="high"}); ctx.advance(0.3)
  ctx.eq(all()[1].entry.addon,"SellThat","origin"); ctx.eq(S.Summary().urgent,1,"urgent")
  for i=1,30 do src.Send({type="n",title="N"..string.char(64+i)}) end; ctx.advance(60)
  local n=0; for _,r in ipairs(all()) do if r.entry.title:find("^N") then n=n+1 end end; ctx.ok(n>=19,"many: "..n)
  local W=ctx.ns.Window; W.Show(); ctx.advance(0.6); ctx.ok(W.IsShown(),"window with this library"); ctx.eq(ctx.ns.Capture.errors,0,"no errors "..tostring(ctx.ns.Capture.lastError))
end)

ct.test("shared notices: temporary ones, from a notice or a whole source, stay out of the history",{failOnError=true},function(ctx)
  local lib=LibStub("LibThatThat-1.0"); local S=ctx.ns.Store
  local demo=assert(lib.RegisterNotices("DemoAddon",{title="Demo",saved={},temporary=true}))
  demo.Send({type="demo",title="Before the listener"})
  ctx.advance(25); ctx.ns.Capture.Scan(); ctx.advance(0.3)
  local src=assert(lib.RegisterNotices("KeepThat",{title="Keep That",saved={}}))
  ctx.eq(demo.Send({type="demo",title="Coach",temporary=false}),true,"a demo source"); ctx.eq(src.Send({type="demo",title="Sample",key="a",temporary=true}),true,"one sample")
  ctx.advance(0.3); src.Send({type="demo",title="Sample again",key="a",temporary=true}); ctx.advance(30)
  ctx.eq(#(S.View({hidden=true})),0,"none kept")
  ctx.eq(src.Send({type="stock",title="Low on arrows"}),true,"a real one"); ctx.advance(0.3)
  ctx.eq(#(S.View({hidden=true})),1,"kept"); ctx.eq(ctx.ns.Capture.errors,0,"no errors")
end)

ct.test("shared notices: private ones stay out of the history, a muted one is saved as muted",{failOnError=true},function(ctx)
  local lib=LibStub("LibThatThat-1.0"); local S=ctx.ns.Store; ctx.advance(25); ctx.ns.Capture.Scan()
  local quiet=assert(lib.RegisterNotices("WhisperAddon",{title="Whispers",saved={},private=true})); local src=assert(lib.RegisterNotices("KeepThat",{title="Keep That",saved={},category="loot"}))
  quiet.Send({type="whisper",title="Hello"}); src.Send({type="whisper",title="Hello again",private=true}); ctx.advance(30)
  ctx.eq(#(S.View({hidden=true})),0,"none kept")
  ctx.ns.OnScreen.Set("category","loot",{muted=true}); src.Send({type="kept",title="Kept 4 Runecloth"}); ctx.advance(0.3)
  local rows=S.View({hidden=true}); ctx.eq(#rows,1,"kept"); ctx.eq(rows[1].entry.result,"muted","as muted"); ctx.eq(#(S.View()),0,"and hidden"); ctx.eq(ctx.ns.Capture.errors,0,"no errors")
end)

ct.test("shared notices: a mute that comes while a notice still waits saves it as muted, not as missed",{failOnError=true},function(ctx)
  local lib=LibStub("LibThatThat-1.0"); local S=ctx.ns.Store; ctx.advance(25); ctx.ns.Capture.Scan()
  local src=assert(lib.RegisterNotices("KeepThat",{title="Keep That",saved={},category="loot"}))
  src.Send({type="kept",title="Kept 4 Runecloth"}); ctx.ns.OnScreen.Set("category","loot",{muted=true}); ctx.advance(0.5)
  local rows=S.View({hidden=true}); ctx.eq(#rows,1,"kept"); ctx.eq(rows[1].entry.result,"muted","as muted"); ctx.eq(#(S.View()),0,"and hidden")
end)

ct.test("shared notices: what was sent before MissedThat listened is kept once, also after later news",{failOnError=true},function(ctx)
  local lib=LibStub("LibThatThat-1.0"); local S=ctx.ns.Store; ctx.advance(25); ctx.ns.Capture.Scan()
  local src=assert(lib.RegisterNotices("KeepThat",{title="Keep That",saved={}}))
  src.Send({type="stock",title="Low on arrows",key="a"}); src.Send({type="kept",title="Kept 4 Runecloth"}); ctx.advance(0.3)
  S.Clear() -- from here the first listener keeps nothing of these, so a second one can start late
  local sources=ctx.ns.Capture.sources; for i=#sources,1,-1 do if sources[i].id=="libthatthat" then table.remove(sources,i) end end
  local observe,during=lib.ObserveNotices,0
  lib.ObserveNotices=function(_,f) local inside=true; local h=assert(observe("MissedThatLate",function(...) if inside then during=during+1 end; f(...) end)); inside=false; return h end
  assert(loadfile(package.path:match("^(.-)/%?%.lua").."/../MissedThat/Sources/LibThatThat.lua"))("MissedThat",ctx.ns)
  ctx.ns.Capture.Scan(); lib.ObserveNotices=observe
  local function all() return (S.View({hidden=true})) end
  ctx.eq(during,0,"not inside the call"); ctx.eq(#all(),0,"nothing yet"); ctx.advance(0.3); ctx.eq(#all(),2,"both, once")
  ctx.advance(30); ctx.ns.Capture.Scan(); ctx.advance(0.3); ctx.eq(#all(),2,"still once after their end")
  for _,r in ipairs(all()) do ctx.eq(r.entry.count,1,r.entry.title); ctx.eq(r.entry.result,"shown","result") end
  ctx.eq(ctx.ns.Capture.errors,0,"no errors")
end)
