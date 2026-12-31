-- Rebuilds Computer.UpgradeTower in both plots, with its port panel, power supply, and slots.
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

local CH=game:GetService("ChangeHistoryService") local rec=CH:TryBeginRecording("PC tower with real ports") local out={}
local SS=game.ServerStorage local ret=SS:FindFirstChild("RetiredArt") or Instance.new("Folder") ret.Name="RetiredArt" ret.Parent=SS
local ok,err=pcall(function()
local pb=board("PcBoard",{surface=0,w=1.6,h=1.75,pcb="3f5a38",trace="557548",cpu=V(0,.37,.35),ram={V(0,.37,-.4),V(0,.37,-.55)},slot="1f2023",slot2="8a8272",sink="8a857a",cap="4a5a7a",plug="ddd2b0",atx=.4,io=.72,ioBlocks={{0,.13,"2b2d30"},{-.19,.2,"2b2d30"},{-.42,.22,"2b2d30"}},pcie={{-.31,.2,.6,"e6dfc8"},{-.65,.0,1.05,"6b4a35"},{-.8,.35,.4,"e6dfc8"}},chip=V(0,-.33,-.4),battery=V(0,-.12,-.25),sata=-.45,sataColor="8a4038",ics={{-.13,-.05,.08,.12},{-.5,-.35,.07,.1},{-.48,.5,.09,.09}},seed=9}) local old=ram("Original_pc_ram",{depth=.24,len=.8,pcb="4b5a34",chips=4})
for plot,place in {StarterPlot=C(3.35,-3,-.35),OfficePlot=C(5.4,-2.98,-.35)} do local pc=SS[plot].Computer local keep=pc.WorldPivot local prev=pc.UpgradeTower local oc,og=prev.Original_pc_cpu,prev.Original_pc_gpu
 local T=Instance.new("Model") T.Name="UpgradeTower" local W,Ht,D,c=2,2.7,1,1.72 local G=group() local shell,dark,inner="c9c0a8","35322c","8d8776"
 local function solid(name,x,y,z,sx,sy,sz,col,mat) local p=Instance.new("Part") p.Name=name p.Anchored=true p.TopSurface=0 p.BottomSurface=0 p.Size=V(sx,sy,sz) p.Color=H(col) p.Material=mat or Pl p.CFrame=C(x,y,z) p.Parent=T return p end
 local back=solid("BackPanel",0,Ht/2+.04,.47,W,Ht-.08,.06,inner,Me) T.PrimaryPart=back
 solid("Top",0,Ht-.035,0,W,.07,D,shell) solid("Bottom",0,.115,0,W,.07,D,shell) solid("Side",-W/2+.035,Ht/2+.04,0,.07,Ht-.08,D,shell) local io=solid("PortPanel",W/2-.02,Ht/2+.04,0,.04,Ht-.08,D,"b4b8bc",Me)
 for _,s in {-1,1} do for _,z in {-.35,.35} do G.box(s*.8,.04,z,.2,.08,.16,dark) end end
 -- front lip and side vents
 for _,q in {{0,Ht-.03,W,.06},{0,.12,W,.08}} do G.box(q[1],q[2],-.5,q[3],q[4],.03,"b8af97") end for _,s in {-1,1} do G.box(s*(W/2-.03),Ht/2+.04,-.5,.06,Ht-.08,.03,"b8af97") end
 for i=0,9 do G.box(-W/2-.002,1.1+i*.09,-.02,.01,.03,.5,dark) end
 -- shelf and power supply
 G.box(.2,.8,.02,1.5,.03,.9,"9a9484",Me) G.box(.42,.46,.05,1.06,.6,.8,"5e6166",Me) G.box(.42,.46,-.355,.86,.44,.012,"d9d3c0") G.box(.42,.6,-.363,.7,.05,.006,"8a4038") for i=0,4 do G.box(.42-(i%2)*.06,.52-i*.045,-.363,.56-(i%3)*.1,.014,.006,"4a463e") end
 local path={V(-.05,.55,.15),V(-.3,.6,.1),V(-.66,.78,.1),V(-.78,1.15,.2),V(-.78,1.7,.24),V(-.74,2.02,.18),V(-.57,2.12,.2),V(-.56,2.12,.32)}
 for k,col in {"202226","8a2f2a","c9a53a","202226","c96f2a"} do local o=V(((k-1)%3-1)*.035,(k-3)*.045,(k%2)*.035) local last for n=1,#path-1 do local a,b,p0,p3=path[n],path[n+1],path[n-1] or path[n],path[n+2] or path[n+1] for t=0,3 do local x=t/4 local p=.5*(2*a+(b-p0)*x+(2*p0-5*a+4*b-p3)*x^2+(3*a-p0-3*b+p3)*x^3)+o if last and (p-last).Magnitude>.01 then local mid=(p+last)/2 local q=G.box(0,0,0,(p-last).Magnitude+.02,.036,.036,col,nil,Cyl) q.CFrame=CFrame.lookAlong(mid,(p-last).Unit,math.abs((p-last).Unit.Y)>.95 and Vector3.xAxis or Vector3.yAxis)*CFrame.Angles(0,math.rad(90),0) end last=p end end end
 G.box(-.56,2.12,.29,.13,.48,.07,"ddd2b0") 
 -- port panel details. x = outside face; u runs front to back, v is height
 local X=W/2 local function f(v,u,h,w,t,col,mat,shape,lift) return G.box(X+(lift or 0)+t/2,v,u,t,h,w,col,mat,shape) end
 local function socket(v,u,h,w,col) f(v,u,h,w,.012,"0d0e10") for _,s in {-1,1} do f(v+s*(h/2+.01),u,.02,w+.04,.045,col or "d3d6d9",Me) f(v,u+s*(w/2+.01),h,.02,.045,col or "d3d6d9",Me) end end
 local uz=.2 f(c+.3,uz,1.18,.42,.008,"d3d6d9",Me) -- shield
 -- keyboard and mouse
 for i,col in {"6d58a8","4fa866"} do local u=uz+.09-(i-1)*.18 f(c+.76,u,.15,.15,.03,"26282b",nil,Cyl) f(c+.76,u,.13,.13,.034,col,nil,Cyl) for k=0,5 do local a=k/6*math.pi*2 f(c+.76+math.cos(a)*.036,u+math.sin(a)*.036,.014,.014,.038,"17181a",nil,Cyl) end f(c+.76,u,.03,.018,.038,"17181a") end
 -- video
 socket(c+.53,uz,.13,.3) f(c+.53,uz,.12,.29,.03,"2f5fae") for r=-1,1 do for k=-2,2 do f(c+.53+r*.032,uz+k*.045+(r%2)*.02,.014,.014,.034,"101114",nil,Cyl) end end for _,s in {-1,1} do f(c+.53,uz+s*.185,.045,.045,.05,"c9ccd0",Me,Cyl) end
 -- Ethernet above two USB
 local ev=c+.3 socket(ev,uz,.17,.2) f(ev-.075,uz,.03,.08,.02,"0d0e10") for k=-4,3 do f(ev+.06,uz+.01+k*.02,.05,.009,.02,"e0b04a",Me) end f(ev+.098,uz+.085,.022,.03,.05,"6fd08a") f(ev+.098,uz-.085,.022,.03,.05,"f0b45a")
 for i=0,1 do local u=uz+.1-i*.2 for j=0,1 do local v=c+.12-j*.095 socket(v,u,.05,.13) f(v+.008,u,.018,.11,.03,"e8e4d8") for k=-1.5,1.5 do f(v-.004,u+k*.024,.006,.012,.032,"e0b04a",Me) end end end
 -- sound jacks
 for i,col in {"5aa0d8","6cc06a","e58aa6"} do local u=uz+.13-(i-1)*.13 f(c-.13,u,.1,.1,.03,col,nil,Cyl) f(c-.13,u,.05,.05,.034,"0d0e10",nil,Cyl) end
 -- slot covers
 for i=0,2 do local v=c-.36-i*.14 f(v,.1,.1,.62,.01,"c3c7cb",Me) for k=-5,5 do f(v,.1+k*.05,.05,.02,.013,"3a3c40") end f(v,.44,.05,.05,.03,"d8dadd",Me,Cyl) end
 -- power inlet, switch, fan grille
 local pv,pu=.46,.26 f(pv,.05,.6,.84,.006,"6a6d72",Me) f(pv,pu,.3,.34,.03,"1c1d20") socket(pv,pu,.2,.25,"2a2b2f") for _,q in {{.035,0},{-.03,-.06},{-.03,.06}} do f(pv+q[1],pu+q[2],.055,.018,.04,"d9b25a",Me) end
 f(pv+.2,pu,.07,.14,.03,"1c1d20") f(pv+.2,pu+.02,.05,.05,.045,"b23a34") 
 f(pv,-.17,.46,.46,.012,"17181a",nil,Cyl) for r=1,4 do local s=.46-r*.09 f(pv,-.17,s+.03,s+.03,.012+r*.003,"b9bcc0",Me,Cyl) f(pv,-.17,s,s,.0135+r*.003,"17181a",nil,Cyl) end f(pv,-.17,.44,.02,.03,"b9bcc0",Me) f(pv,-.17,.02,.44,.03,"b9bcc0",Me)
 for _,q in {{.27,.42},{-.27,.42},{.27,-.32},{-.27,-.32}} do f(pv+q[1],q[2],.04,.04,.02,"d8dadd",Me,Cyl) end
 table.insert(out,plot.." tower tris "..G.finish(T))
 local lp=Instance.new("Attachment") lp.Name="InsideLight" lp.Parent=back lp.WorldPosition=V(-.2,2.2,-.5) local light=Instance.new("PointLight") light.Range=5 light.Brightness=.8 light.Parent=lp
 local face=.41 local basis=CFrame.fromMatrix(Vector3.zero,V(0,0,-1),V(0,1,0)) local bx=.165
 local b=pb:Clone() b.Parent=T b:PivotTo(basis+V(bx,c,face))
 for id,p in {pc_cpu=V(bx+.35,c+.37,face),pc_ram=V(bx-.4,c+.37,face),pc_gpu=V(bx,c-.53,face)} do local a=Instance.new("Attachment") a.Name="Slot_"..id a:SetAttribute("SlotId",id) a.Parent=back a.WorldCFrame=basis+p CS:AddTag(a,"PartSlot") local o=(id=="pc_ram" and old or id=="pc_cpu" and oc or og):Clone() o:SetAttribute("OriginalSlotId",id) o:PivotTo(basis+p) o.Parent=T end
 local v=Instance.new("Attachment") v.Name="LeanInView" v.Parent=back v.WorldCFrame=CFrame.lookAt(V(-.45,1.75,-2.6),V(.08,1.42,.2))
 -- move the working ports here
 for id,q in {pwr_in={pv,pu},eth_1={ev,uz}} do local a for _,d in pc:GetDescendants() do if d:IsA("Attachment") and d.Name==id and d:GetAttribute("PortType") then a=d end end a.Parent=io a.WorldCFrame=CFrame.lookAlong(V(X+.03,q[1],q[2]),V(1,0,0)) local k=id=="pwr_in" and 0 or 1
  local function g(x,y,z) return io.CFrame:PointToObjectSpace(V(x,y,z)) end a:SetAttribute("CableGuide1",g(1.62,.1+k*.14,q[2]+.1)) a:SetAttribute("CableGuide2",g(1.35,.1,.85+k*.14)) a:SetAttribute("CableGuide3",g(.6,.1,1.0+k*.16)) end
 T:PivotTo(pc:GetPivot()*place*CFrame.Angles(0,math.rad(15),0)*T:GetPivot()) prev:Destroy() T.Parent=pc pc.WorldPivot=keep
 local wt=pc:FindFirstChild("WorkstationTower",true) if wt then local f=Instance.new("Model") f.Name="OfficeWorkstationTower" f.Parent=ret for _,d in pc:GetChildren() do if d.Name=="WorkstationTower" or d.Name=="TowerBezel" or d.Name=="IntakeVent" or d.Name=="WorkstationLED" or d.Name=="Recess" or d.Name=="SocketRim" or d.Name=="Contact" or d.Name:find("RJ45") then d.Parent=f end end end
 local rio=pc:FindFirstChild("RearIO") if rio and rio:FindFirstChild("Recess") then local f=Instance.new("Model") f.Name="MonitorSockets" f.Parent=ret for _,d in rio:GetChildren() do if d.Name=="Recess" or d.Name=="SocketRim" or d.Name=="Contact" or d.Name:find("RJ45") then d.Parent=f end end end
end pb:Destroy() old:Destroy() end)
if rec then CH:FinishRecording(rec,Enum.FinishRecordingOperation.Commit) end return tostring(ok).." "..tostring(err).." "..table.concat(out," | ")
