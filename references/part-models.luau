-- Builds the detailed server motherboard and RAM models in ReplicatedStorage.PartTemplates.
-- Its last loop (PcBoard in each UpgradeTower) is outdated: run pc-tower-model.luau afterwards.
-- Run in Studio in Edit mode (command bar or the Studio connector). Not game code: Rojo does not sync this folder.
local CS=game:GetService("CollectionService") local PT=game.ReplicatedStorage.PartTemplates
local H=Color3.fromHex local V=Vector3.new local C=CFrame.new local Pl,Me=Enum.Material.SmoothPlastic,Enum.Material.Metal
local Cyl=Enum.PartType.Cylinder
-- collects boxes by material, then merges each group into one union
local function group() local g={[Pl]={},[Me]={}} local G={}
 function G.box(x,y,z,sx,sy,sz,color,mat,shape,rot) local p=Instance.new("Part") p.Anchored=true p.TopSurface=0 p.BottomSurface=0 if shape then p.Shape=shape end p.Size=V(sx,sy,sz) p.Color=H(color) p.Material=mat or Pl p.CFrame=C(x,y,z)*(rot or CFrame.identity) table.insert(g[mat or Pl],p) return p end
 function G.finish(model) local tris=0 for mat,list in g do if #list>0 then for _,p in list do p.Parent=workspace end local first=table.remove(list,1) local ok,u=pcall(function() return #list>0 and first:UnionAsync(list,Enum.CollisionFidelity.Box,Enum.RenderFidelity.Precise) or first:Clone() end) first:Destroy() for _,p in list do p:Destroy() end if not ok then error("union "..tostring(u)) end
   u.Name=mat==Me and "MetalParts" or "Parts" u.Anchored=true u.CanCollide=false u.Material=mat u.Parent=model if u:IsA("UnionOperation") then u.UsePartColor=false tris+=u.TriangleCount end end end return tris end
 return G end
local function base(model,name,x,y,z,sx,sy,sz,color) local p=Instance.new("Part") p.Name=name p.Anchored=true p.CanCollide=false p.TopSurface=0 p.BottomSurface=0 p.Material=Pl p.Color=H(color) p.Size=V(sx,sy,sz) p.CFrame=C(x,y,z) p.PivotOffset=p.CFrame:Inverse() p.Parent=model model.PrimaryPart=p return p end

local function board(name,o) local m=Instance.new("Model") m.Name=name local s=o.surface local W,Ht=o.w,o.h
 local oy=o.oy or 0 base(m,"Board",s-.03,oy,0,.06,Ht,W,o.pcb) local G=group()
 local function b(y,z,h,w,t,color,mat,shape,lift) return G.box(s+(lift or 0)+t/2,y,z,t,h,w,color,mat,shape) end
 local top,bot,L,R=oy+Ht/2,oy-Ht/2,W/2,-W/2
 -- traces
 local cy,cz=o.cpu.Y,o.cpu.Z local rz=o.ram[1].Z local ry=o.ram[1].Y
 for i=0,9 do b(cy-.17+i*.038,(cz-.21+rz+.05)/2,.009,math.abs(cz-.21-rz-.05),.004,o.trace) end
 for i=0,7 do b((bot+cy)/2-.02,cz+.13-i*.034,(cy-bot)*.72,.008,.004,o.trace) end
 for i=0,6 do b(ry-.52-i*.02,(rz+R)/2+.02,.007,math.abs(rz-R)*.75,.004,o.trace) end
 for i=0,5 do b(bot*.62,R+.2+i*.022,.3,.007,.004,o.trace) end
 -- mounting holes
 for _,p in {{top-.05,L-.05},{top-.05,R+.05},{bot+.05,L-.05},{bot+.05,R+.05},{-.08,R+.05}} do b(p[1],p[2],.075,.075,.008,"c9a24a",Me,Cyl) b(p[1],p[2],.04,.04,.012,"15171a",nil,Cyl) end
 -- CPU socket: frame, pin field, lever
 b(cy,cz,.44,.44,.02,"d6d2c4") for _,q in {{.2,0,.05,.46},{-.2,0,.05,.46},{0,.2,.46,.05},{0,-.2,.46,.05}} do b(cy+q[1],cz+q[2],q[3],q[4],.05,"b9bcc0",Me) end
 b(cy,cz,.33,.33,.024,"3a3528") for i=-5,5 do for j=-5,5 do if math.abs(i)>1 or math.abs(j)>1 then b(cy+i*.028,cz+j*.028,.013,.013,.029,"d9b25a",Me) end end end
 b(cy,cz-.245,.42,.016,.03,"d5d8dc",Me) b(cy-.215,cz-.262,.03,.05,.03,"d5d8dc",Me)
 -- power stage: chokes, heatsinks, capacitors
 for i=0,4 do b(cy+.265,cz-.17+i*.085,.05,.066,.06,"6d7176") b(cy+.265,cz-.17+i*.085,.03,.04,.064,"8b9096") end
 for i=0,8 do b(cy+.325,cz-.19+i*.0475,.05,.03,.1,o.sink,Me) end b(cy+.325,cz,.05,.42,.04,o.sink,Me)
 for i=0,5 do local z=cz-.19+i*.076 b(cy-.275,z,.055,.055,.085,o.cap,nil,Cyl) b(cy-.275,z,.05,.05,.004,"d3d6d9",Me,Cyl,.085) b(cy-.275,z+.017,.05,.012,.0865,"1d1f22") end
 -- RAM slots with clips
 for i,p in o.ram do b(p.Y,p.Z,.92,.085,.03,"17181b") for _,d in {-.031,.031} do b(p.Y,p.Z+d,.92,.02,.065,i%2==0 and o.slot2 or o.slot) end b(p.Y-.08,p.Z,.02,.06,.06,"17181b")
  for _,e in {-1,1} do b(p.Y+e*.475,p.Z,.05,.09,.11,"e6e3d8") b(p.Y+e*.455,p.Z,.02,.04,.14,"e6e3d8") end end
 -- 24-pin and 8-pin power
 local py=o.atx b(py,R+.075,.46,.11,.1,o.plug) for i=0,11 do for _,d in {-.024,.024} do b(py-.2+i*.0365,R+.075+d,.024,.03,.102,"1b1c1e") end end b(py,R+.012,.09,.02,.08,o.plug)
 b(top-.06,L-.26,.09,.17,.09,"1c1d20") for i=0,3 do for _,d in {-.02,.02} do b(top-.06+d,L-.32+i*.04,.024,.026,.092,"4a4c50") end end
 -- rear ports
 local iy=o.io for i,q in o.ioBlocks or {{0,.11,"3a6fb0"},{-.125,.11,"2b2d30"},{-.255,.13,"2b2d30"},{-.39,.11,"3a6fb0"}} do b(iy+q[1],L-.075,q[2],.16,i==3 and .15 or .13,"c3c7cb",Me) b(iy+q[1],L+.001,q[2]*.66,.012,.08,q[3],nil,nil,.025) end
 for i,c in {"6fae5a","4f8fd0","d98aa8"} do b(iy-.485-(i-1)*.06,L-.06,.05,.12,.055,"242629") b(iy-.485-(i-1)*.06,L+.002,.03,.012,.03,c,nil,nil,.012) end
 -- expansion slots
 for _,q in o.pcie do local len=q[3] b(q[1],q[2],.075,len,.03,"17181b") for _,d in {-.027,.027} do b(q[1]+d,q[2],.02,len,.075,q[4]) end b(q[1],q[2]+len*.32,.06,.016,.07,q[4]) b(q[1],q[2]-len/2-.02,.06,.04,.085,q[4]) end
 -- chipset heatsink
 local h=o.chip b(h.Y,h.Z,.17,.25,.03,o.sink,Me) for i=0,5 do b(h.Y-.07+i*.028,h.Z,.014,.25,.075,o.sink,Me) end
 -- SSD connector and standoff
 if o.ssd then b(o.ssd.Y,o.ssd.Z,.2,.07,.055,"1c1d20") b(o.ssd.Y,o.ssd.Z-.035,.17,.02,.03,"d9b25a",Me) end
 -- battery, storage ports, chips, header pins
 local t=o.battery b(t.Y,t.Z,.15,.15,.02,"1b1c1e",nil,Cyl) b(t.Y,t.Z,.125,.125,.035,"d5d8dc",Me,Cyl) b(t.Y,t.Z,.05,.012,.038,"9a9da2",Me) b(t.Y,t.Z,.012,.05,.038,"9a9da2",Me)
 for i=0,3 do b(o.sata-i*.075,R+.05,.055,.09,.07,o.sataColor) b(o.sata-i*.075,R+.03,.03,.012,.072,"0f1012") end
 for _,q in o.ics do for i=-2,2 do b(q[1],q[2]+i*q[4]*.17,q[3]+.024,.008,.012,"c9ccd0",Me) end b(q[1],q[2],q[3],q[4],.026,"17181b") b(q[1]+q[3]*.3,q[2]+q[4]*.32,.012,.012,.028,"6b6e72") end
 b(bot+.035,.02,.05,.2,.02,"17181b") for i=0,6 do for _,d in {-.011,.011} do b(bot+.035+d,-.06+i*.027,.008,.008,.07,"d9b25a",Me) end end
 b(bot+.035,.27,.05,.13,.02,"17181b") for i=0,4 do for _,d in {-.011,.011} do b(bot+.035+d,.22+i*.025,.008,.008,.07,"d9b25a",Me) end end
 -- tiny surface parts
 local r=Random.new(o.seed) for _=1,46 do local y,z=r:NextNumber(bot+.07,top-.07),r:NextNumber(R+.17,L-.18) if math.abs(y-cy)>.26 or math.abs(z-cz)>.28 then local v=r:NextInteger(0,1)==0 b(y,z,v and .022 or .011,v and .011 or .022,.012,r:NextInteger(0,2)==0 and "b99a68" or "1f2124") end end
 -- printed outlines
 for _,p in o.ram do for _,d in {-.056,.056} do b(p.Y,p.Z+d,1.02,.005,.005,"dfe6df") end end b(h.Y+.1,h.Z,.005,.28,.005,"dfe6df") b(h.Y-.1,h.Z,.005,.28,.005,"dfe6df")
 local tris=G.finish(m) return m,tris end

local function ram(name,o) local m=Instance.new("Model") m.Name=name local D,L=o.depth,o.len local th=.03
 base(m,"Stick",.03+D/2,0,0,D-.06,L-.04,th,o.pcb) local G=group()
 for _,q in {{.055,.05},{D*.5+.02,.1},{D-.03,.06}} do for _,e in {-1,1} do G.box(q[1],e*(L/2-.01),0,q[2],.02,th,o.pcb) end end
 G.box(.03,(L/2-.06)/2-.03,0,.05,L/2-.03,th,o.pcb) G.box(.03,-(L/2+.0)/2-.045,0,.05,L/2-.11,th,o.pcb)
 local pitch=L/30 for i=-14,14 do if i~=-3 and i~=-2 then for _,sd in {-1,1} do G.box(.028,i*pitch,sd*(th/2+.002),.045,pitch*.62,.005,"e0b04a",Me) end end end
 if o.chips then for _,sd in {-1,1} do for i=1,o.chips do local y=(i-(o.chips+1)/2)*(L-.08)/o.chips G.box(D*.62,y,sd*(th/2+.011),D*.5,(L-.08)/o.chips*.74,.022,"17181b") G.box(D*.62+D*.18,y+(L-.08)/o.chips*.24,sd*(th/2+.0225),.012,.012,.002,"5b5e62") end
   for i=-9,9 do G.box(.075,i*L/21,sd*(th/2+.003),.014,.022,.007,i%3==0 and "1f2124" or "b99a68") end end
  if o.label then for _,sd in {-1,1} do G.box(D*.62,.05*sd,sd*(th/2+.0235),D*.42,L*.42,.003,"eeeae0") G.box(D*.62+D*.11,.05*sd,sd*(th/2+.0255),D*.07,L*.34,.002,o.label) for i=0,8 do G.box(D*.62-D*.09,.05*sd-L*.15+i*L*.028,sd*(th/2+.0255),D*.13,i%3==0 and .012 or .006,.002,"202124") end end end end
 if o.plate then for _,sd in {-1,1} do local z=sd*(th/2+.014) G.box(D*.62+.01,0,z,D*.66,L*.97,.028,o.plate,Me) for i=-4,4 do G.box(D*.55,i*L*.095,z+sd*.016,D*.36,L*.03,.006,o.groove) end G.box(D*.85,0,z+sd*.016,.02,L*.9,.006,o.accent) G.box(D*.45,L*.3,z+sd*.018,D*.2,L*.18,.006,o.accent) end
  if o.bar then G.box(D+.02,0,0,.05,L*.94,.06,o.bar) for _,e in {-1,0,1} do G.box(D+.02,e*L*.46,0,.056,.035,.07,o.accent,Me) end else for i=-6,6 do G.box(D+.015,i*L*.07,0,.045,L*.04,.075,o.plate,Me) end G.box(D+.005,0,0,.03,L*.95,.07,o.accent) end end
 return m,G.finish(m) end

local CH=game:GetService("ChangeHistoryService") local rec=CH:TryBeginRecording("Detailed motherboards and RAM") local out={}
local ok,err=pcall(function()
local function replace(m,t) local e=PT:FindFirstChild(m.Name) if e then e:Destroy() end m.Parent=PT table.insert(out,m.Name.." tris "..t.." kids "..#m:GetChildren()) end
replace(board("server_board_basic",{surface=.06,w=1.4,h=1.5,oy=.08,pcb="1f5b3d",trace="2f7852",cpu=V(0,.3,.25),ram={V(0,.3,-.17),V(0,.3,-.35)},slot="24262a",slot2="2d5f96",sink="9aa1a8",cap="3a4046",plug="ece6d2",atx=.36,io=.66,pcie={{-.215,.18,.62,"24262a"},{-.58,.2,.56,"24262a"}},chip=V(0,-.565,-.36),ssd=V(0,-.38,.19),battery=V(0,-.215,-.27),sata=-.2,sataColor="2d5f96",ics={{-.09,-.52,.07,.1},{-.48,.6,.06,.06},{-.3,.62,.05,.09}},seed=4}))
local sr,st=ram("server_ram_basic",{depth=.3,len=.86,pcb="1f5b3d",chips=9,label="3f7fb5"}) replace(sr,st)
replace(ram("pc_ram_basic",{depth=.27,len=.8,pcb="1f5b3d",chips=8,label="6ea8d8"}))
replace(ram("pc_ram_pro",{depth=.28,len=.8,pcb="17191c",plate="4a545f",groove="2b3138",accent="36b8a6"}))
replace(ram("pc_ram_elite",{depth=.28,len=.8,pcb="17191c",plate="202228",groove="121316",accent="d9a441",bar="f4ead2"}))
local pb,pt=board("PcBoard",{surface=0,w=1.6,h=1.75,pcb="3f5a38",trace="557548",cpu=V(0,.37,.35),ram={V(0,.37,-.4),V(0,.37,-.55)},slot="1f2023",slot2="8a8272",sink="8a857a",cap="4a5a7a",plug="ddd2b0",atx=.4,io=.72,ioBlocks={{0,.13,"2b2d30"},{-.19,.2,"2b2d30"},{-.42,.22,"2b2d30"}},pcie={{-.31,.2,.6,"e6dfc8"},{-.65,.0,1.05,"6b4a35"},{-.8,.35,.4,"e6dfc8"}},chip=V(0,-.33,-.4),battery=V(0,-.12,-.25),sata=-.45,sataColor="8a4038",ics={{-.13,-.05,.08,.12},{-.5,-.35,.07,.1},{-.48,.5,.09,.09}},seed=9})
table.insert(out,"PcBoard tris "..pt)
local old,ot=ram("Original_pc_ram",{depth=.24,len=.8,pcb="4b5a34",chips=4})
for _,plot in {"StarterPlot","OfficePlot"} do local T=game.ServerStorage[plot].Computer.UpgradeTower local slot=T.PrimaryPart["Slot_pc_cpu"].WorldCFrame
 for _,n in {"Board","PcBoard","Original_pc_ram"} do local e=T:FindFirstChild(n) if e then e:Destroy() end end
 local b=pb:Clone() b.Parent=T b:PivotTo(slot*C(0,-.37,-.35)) local r=old:Clone() r:SetAttribute("OriginalSlotId","pc_ram") r:PivotTo(T.PrimaryPart["Slot_pc_ram"].WorldCFrame) r.Parent=T end
pb:Destroy() old:Destroy()
end)
if rec then CH:FinishRecording(rec,Enum.FinishRecordingOperation.Commit) end return tostring(ok).." "..tostring(err).."\n"..table.concat(out,"\n")
