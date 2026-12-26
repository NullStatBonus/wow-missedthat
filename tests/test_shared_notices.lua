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
