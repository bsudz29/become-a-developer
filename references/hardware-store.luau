-- Builds the hardware store: a round hall shaped like a giant CPU cooler on a circuit-board plaza.
-- Studio Edit-mode command script, not a Rojo script. Rerunning it replaces workspace.HardwareStore.
-- Needs the StoreFan and StoreRings assets (see handoff.md) inside ServerStorage.StoreMeshes, unless the current store already has them.
-- Needs ReplicatedStorage.PartTemplates, and the shop's own display models in the current store.
local CS=game:GetService("CollectionService") local SS=game.ServerStorage local T=game.ReplicatedStorage.PartTemplates
local V,C,A,rad=Vector3.new,CFrame.new,CFrame.Angles,math.rad local M=Enum.Material
local function H(s) return Color3.fromHex(s) end
local old=workspace:FindFirstChild("HardwareStore")
local S=Instance.new("Model") S.Name="HardwareStoreBuilding" S.Parent=workspace
local function group(n,p) local g=Instance.new("Model") g.Name=n g.Parent=p or S return g end
local function part(p,n,cf,sz,col,mat,o) local q=Instance.new("Part") q.Name=n q.Anchored=true q.TopSurface=0 q.BottomSurface=0 q.Size=sz q.CFrame=cf q.Color=H(col) q.Material=mat or M.SmoothPlastic q.CanTouch=false if o then for k,v in o do q[k]=v end end q.Parent=p return q end
local deco={CanCollide=false,CanQuery=false,CastShadow=false}
local function cyl(p,n,cf,r,h,col,mat,o) local q=part(p,n,cf*A(0,0,rad(90)),V(h,r*2,r*2),col,mat,o) q.Shape=Enum.PartType.Cylinder return q end
local function csg(base,neg,adds) local r=base if adds and #adds>0 then r=base:UnionAsync(adds) for _,a in adds do a:Destroy() end base:Destroy() end if neg and #neg>0 then local n=r:SubtractAsync(neg,Enum.CollisionFidelity.PreciseConvexDecomposition) for _,a in neg do a:Destroy() end r:Destroy() r=n end r.UsePartColor=true r.Anchored=true return r end
local function find(n) local src=(SS:FindFirstChild("StoreMeshes") and SS.StoreMeshes:FindFirstChild(n,true)) or old:FindFirstChild(n,true) assert(src,n) while not src:IsA("MeshPart") do src=src:FindFirstChildWhichIsA("MeshPart",true) end return src end
local function ring(p,n,cf,ro,ri,h,col,mat,o) local q=find("ring_"..n):Clone() q.Name="ring_"..n for _,d in q:GetChildren() do d:Destroy() end q.TextureID="" q.Anchored=true q.CanCollide=false q.CanTouch=false q.CFrame=cf q.Color=H(col) q.Material=mat or M.SmoothPlastic if o then for k,v in o do q[k]=v end end q.Parent=p return q end
local function text(p,face,str,col,font,px,align) local g=Instance.new("SurfaceGui") g.Face=face g.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud g.PixelsPerStud=px or 60 g.LightInfluence=0 g.MaxDistance=140 g.Parent=p local t=Instance.new("TextLabel") t.BackgroundTransparency=1 t.Size=UDim2.fromScale(.94,.8) t.Position=UDim2.fromScale(.03,.1) t.Text=str t.TextColor3=H(col) t.Font=font or Enum.Font.GothamBold t.TextScaled=true if align then t.TextXAlignment=align end t.Parent=g return t end
local TEAL,AMBER,VIO="5fd0bb","f0a94a","a77bf5" local DARK,MID,ALU,FLOOR="23272d","353b43","aab1b8","b9bdc2"
local O=C(0,0,-62) local R=24 local Ht=13
local function pol(a,r,y) return O*A(0,rad(a),0)*C(0,y,r) end -- local +Z points outward, 0 degrees is the front

---- shell
local sh=group("Shell")
cyl(sh,"ShopFloor",O*C(0,.1,0),R+.4,.2,FLOOR,M.Slate) cyl(sh,"FloorCore",O*C(0,.12,0),13.2,.2,"2b3036",M.Slate)
ring(sh,"FloorRing",O*C(0,.225,0),13.5,13.2,.03,"d8c08a",M.Metal,deco)
for i=0,23 do local a=i*15+7.5 local w=2*R*math.tan(rad(7.5))+.12 local front=a<10 or a>350 local win=not front and (a<25 or a>335)
 if front then part(sh,"Lintel",pol(a,R,Ht-1.6),V(w,3.4,.5),DARK,M.Metal)
 elseif win then part(sh,"WindowBase",pol(a,R,.7),V(w,1.1,.5),DARK,M.Metal) part(sh,"Window",pol(a,R,6.2),V(w,10,.2),"bfe0ea",M.Glass,{Transparency=.65}) part(sh,"WindowTop",pol(a,R,Ht-.75),V(w,1.8,.5),DARK,M.Metal)
 else part(sh,"Wall",pol(a,R,5.6),V(w,10.9,.5),DARK,M.Concrete) part(sh,"HighWindow",pol(a,R,11.85),V(w,1.5,.2),"bfe0ea",M.Glass,{Transparency=.55}) part(sh,"WallTop",pol(a,R,12.8),V(w,.5,.5),DARK,M.Metal) end end
local ra,rb=cyl(workspace,"RoofCollision",O*C(0,Ht+.25,0),R+.7,.5,MID,M.Metal),cyl(workspace,"RoofCollision",O*C(0,Ht+.25,0),13,1.5,MID,M.Metal) local rc=csg(ra,{rb}) rc.Name="RoofCollision" rc.Transparency=1 rc.CastShadow=false rc.Parent=sh ring(sh,"Roof",O*C(0,Ht+.25,0),R+.7,13,.5,MID,M.Metal) ring(sh,"RoofLip",O*C(0,Ht+.7,0),R+.9,R+.3,.7,DARK,M.Metal)
cyl(sh,"Skylight",O*C(0,Ht+.2,0),13.1,.2,"cfe8f2",M.Glass,{Transparency=.75}) ring(sh,"SkylightTrim",O*C(0,Ht-.15,0),13.3,12.6,.5,"d8dce0",M.Metal)
ring(sh,"CeilingGlow",O*C(0,Ht-.06,0),14,13.6,.12,"fff3df",M.Neon,deco)
for i=0,11 do local a=i*30+15 part(sh,"RoofBeam",pol(a,18.6,Ht-.35),V(.5,.7,10.6),"49515a",M.Metal,{CanCollide=false}) part(sh,"BeamLight",pol(a+15,18.8,Ht-.06),V(.35,.1,7),"fff3df",M.Neon,deco) end
---- cooling fins
local fins=group("CoolingFins") local n=78
for i=0,n-1 do local a=i*360/n if a>21 and a<339 then local k=math.abs(a>180 and a-360 or a)/180 local h=11.5+5*k^1.3 local d=2.6+1.2*k part(fins,"Fin",pol(a,R+1.0+d/2,h/2+.3)*A(0,rad(16),0),V(.34,h,d),ALU,M.Metal,{Reflectance=.06}) if i%3==0 then part(fins,"FinLight",pol(a+360/n/2,R+.42,5.4),V(.22,9.6,.12),a<180 and AMBER or TEAL,M.Neon,deco) end end end
for i=0,23 do local a=i*15+7.5 if a>25 and a<335 then part(fins,"FinBase",pol(a,R+2,.35),V(7.2,.7,4.6),DARK,M.Concrete) end end
---- roof fan
local top=group("RoofFan") local fy=Ht+8 ring(top,"FanDrum",O*C(0,Ht+3.2,0),15.6,14.6,5.6,"2a2e34",M.Metal) for i=0,35 do part(top,"DrumVent",pol(i*10,15.62,Ht+3),V(.5,3.4,.12),i<18 and AMBER or TEAL,M.Neon,deco) part(top,"DrumRib",pol(i*10+5,15.75,Ht+3.2),V(.35,5.2,.5),ALU,M.Metal,{CanCollide=false}) end
ring(top,"FanShroud",O*C(0,fy,0),17.4,16.3,4.2,"2a2e34",M.Metal) ring(top,"FanRim",O*C(0,fy+2.15,0),17.8,16,.35,ALU,M.Metal) ring(top,"FanGlow",O*C(0,fy-1.7,0),17.55,17.3,.3,"8fe9ff",M.Neon,deco)
for i=0,3 do part(top,"FanFoot",pol(i*90+45,18,fy-.9),V(3.2,3.4,3),"2a2e34",M.Metal) cyl(top,"FanBolt",pol(i*90+45,18.2,fy+.9),.7,.5,ALU,M.Metal) part(top,"FanStrut",pol(i*90+45,9.5,fy-1.85),V(.8,.35,15),"2a2e34",M.Metal,{CanCollide=false}) end
cyl(top,"FanMotor",O*C(0,fy-1.5,0),3.2,.9,"2a2e34",M.Metal,{CanCollide=false})
local sp=group("SpinningBlades",top) local function fanMesh(n,col,o) local src=find(n) local q=src:Clone() q.Name=n q.Anchored=true q.CanCollide=false q.CanQuery=false q.CanTouch=false q.CFrame=O*C(0,fy,0) q.TextureID="" q.Color=H(col) q.Material=M.SmoothPlastic for _,d in q:GetChildren() do d:Destroy() end q.Parent=sp return q end
local hub=fanMesh("store_fan_hub","3a4048") hub.CFrame*=C(0,.025,0) fanMesh("store_fan_blades","3f9a87") sp.PrimaryPart=hub hub.PivotOffset=hub.CFrame:ToObjectSpace(O*C(0,fy,0))
cyl(sp,"HubCap",O*C(0,fy+1.3,0),2.7,.1,"5fd0bb",M.Neon,deco) cyl(sp,"HubPlate",O*C(0,fy+1.33,0),2.45,.12,"23272d",M.SmoothPlastic,deco)
sp:SetAttribute("SpinSpeed",40) sp:SetAttribute("SpinPivot",O*C(0,fy,0)) for _,d in sp:GetChildren() do d:SetAttribute("SpinOffset",(O*C(0,fy,0)):ToObjectSpace(d.CFrame)) end CS:AddTag(sp,"Spinner")
---- entrance: two memory sticks and a graphics card
local en=group("Entrance") local z0=O.Z+R
for _,s in {-1,1} do part(en,"Jamb",C(s*6.55,4.9,z0+.3),V(.8,9.8,1.6),"1b1e23",M.Metal) part(en,"JambLight",C(s*6.1,4.9,z0+.6),V(.12,9.4,.3),"eaf6ff",M.Neon,deco)
 local r=T.pc_ram_elite:Clone() r.Name="GiantMemory" r:ScaleTo(21) r.Parent=en r:PivotTo(CFrame.fromMatrix(V(s*9.4,9.2,z0+3.4),V(s,0,0),V(0,1,0),V(0,0,s))) for _,d in r:GetDescendants() do if d:IsA("BasePart") then d.CanCollide=true d.CanQuery=false end end
 part(en,"MemorySocket",C(s*12,.7,z0+3.4),V(7.6,1.4,3.4),"1b1e23",M.Metal) part(en,"SocketLight",C(s*12,1.42,z0+3.4),V(7.2,.08,3.0),s<0 and TEAL or AMBER,M.Neon,deco) end
part(en,"PortalTop",C(0,9.75,z0+.3),V(13.9,.5,1.6),"1b1e23",M.Metal) part(en,"PortalTopLight",C(0,9.46,z0+.6),V(12.2,.1,.3),"eaf6ff",M.Neon,deco)
local g=T.pc_gpu_elite:Clone() g.Name="GiantGraphicsCard" g:ScaleTo(11.5) g.Parent=en g:PivotTo(CFrame.fromMatrix(V(0,13.6,z0-.3),V(0,0,1),V(0,1,0),V(-1,0,0))) for _,d in g:GetDescendants() do if d:IsA("BasePart") then d.CanCollide=false d.CanQuery=false end end
local sb=part(en,"StoreSign",C(0,14.6,z0+5.1),V(17.5,2.5,.3),"14171b",M.Metal,{CanCollide=false}) part(en,"SignFrame",C(0,14.6,z0+4.98),V(17.9,2.9,.2),"a77bf5",M.Neon,deco) text(sb,Enum.NormalId.Back,"HARDWARE STORE","ffffff",Enum.Font.GothamBlack,50)
for _,s in {-1,1} do part(en,"SignLeg",C(s*6,12.9,z0+4.8),V(.35,1.6,.35),"14171b",M.Metal,deco) end
---- circuit-board plaza
local pl=group("Plaza") local GOLD="d3a94c" local z1=-15.4 local W,L=50,z1-z0
part(pl,"Board",C(0,.1,z0+L/2-.5),V(W,.2,L+1),"1d4a3a",M.SmoothPlastic) part(pl,"BoardEdge",C(0,.06,z0+L/2-.5),V(W+.6,.12,L+1.6),"c9a55a",M.Metal)
part(pl,"Walkway",C(0,.215,z0+L/2),V(9,.05,L),"2b3036",M.Slate)
for _,s in {-1,1} do part(pl,"WalkLight",C(s*4.6,.23,z0+L/2),V(.14,.06,L),s<0 and TEAL or AMBER,M.Neon,deco)
 part(pl,"PathToSpawn",C(s*4.6,.05,-10.7),V(.14,.06,9.4),s<0 and TEAL or AMBER,M.Neon,deco)
 -- traces run in from the edge, turn 45 degrees, then head for the door
 for k=0,7 do local x0,x1=s*(6.2+k*.42),s*(10+k*1.75) local zt=z0+7.4+k*.55 local dx=math.abs(x1-x0) local zc=zt+dx local function tr(ax,az,bx,bz) local d=V(bx-ax,0,bz-az) if d.Magnitude>.05 then part(pl,"Trace",CFrame.lookAlong(V((ax+bx)/2,.215,(az+bz)/2),d.Unit),V(.13,.04,d.Magnitude+.1),GOLD,M.Metal,deco) end end
  local ze=math.min(zc,z1-.6) local f=(ze-zt)/dx tr(x0,z0+1.5,x0,zt) tr(x0,zt,x0+(x1-x0)*f,ze) if zc<z1-1.4 then tr(x1,zc,x1,z1-1) end local ex,ez=(zc<z1-1.4) and x1 or x0+(x1-x0)*f,(zc<z1-1.4) and z1-1 or ze cyl(pl,"Via",C(ex,.23,ez),.24,.06,GOLD,M.Metal,deco) cyl(pl,"ViaHole",C(ex,.245,ez),.1,.06,"14171b",nil,deco) end
 -- capacitors, chip benches and status lights
 for k=0,2 do local x,z=s*22.6,z0+4+k*6.6 cyl(pl,"Capacitor",C(x,1.7,z),1.15,3,"20242b",M.SmoothPlastic) cyl(pl,"CapacitorTop",C(x,3.24,z),1.05,.12,"c9ced3",M.Metal) cyl(pl,"CapacitorBase",C(x,.3,z),1.3,.3,"14171b") part(pl,"CapacitorStripe",C(x-s*1.02,1.7,z),V(.3,2.9,.75),"d9dde1",nil,deco) for _,q in {0,90} do part(pl,"CapacitorScore",C(x,3.31,z)*A(0,rad(q+45),0),V(1.7,.02,.1),"7d838a",nil,deco) end end
 for _,q in {{16.6,15.2},{16.6,4.6}} do local x,z=s*q[1],z0+q[2] part(pl,"ChipBench",C(x,1.15,z),V(5.2,.9,2.6),"1b1d21",M.SmoothPlastic) part(pl,"ChipCore",C(x,.45,z),V(4.6,.6,2),"101215") cyl(pl,"PinOneDot",C(x-2.1,1.61,z+.85),.18,.03,"8b9197",nil,deco) local tx=part(pl,"ChipLabel",C(x,1.6,z),V(3.6,.02,1.2),"1b1d21",nil,deco) tx.CFrame*=A(0,0,0) text(tx,Enum.NormalId.Top,q[2]>10 and "DEVBLOCK\nDB-9000" or "SIT HERE\n8-BIT SEAT","9aa0a6",Enum.Font.Code,60).Rotation=0
  for i=-3,3 do for _,e in {-1,1} do part(pl,"ChipLeg",C(x+i*.68,.75,z+e*1.45),V(.28,.14,.5),"c9ced3",M.Metal,deco) part(pl,"ChipLeg",C(x+i*.68,.48,z+e*1.72),V(.28,.62,.12),"c9ced3",M.Metal,deco) end end end
 for k=0,1 do local x,z=s*7.3,z0+13.5+k*7.6 cyl(pl,"LampPost",C(x,1.5,z),.13,2.8,"c9ced3",M.Metal) cyl(pl,"LampBase",C(x,.35,z),.45,.3,"1b1e23") local b=part(pl,"LampBulb",C(x,3.25,z),V(.95,.95,.95),s<0 and TEAL or AMBER,M.Neon,{Shape=Enum.PartType.Ball,CanCollide=false}) cyl(pl,"LampCollar",C(x,2.92,z),.55,.14,"e8ecef",M.Metal,deco) local pt=Instance.new("PointLight") pt.Color=b.Color pt.Range=11 pt.Brightness=.9 pt.Parent=b end end

---- products
local function flat() return CFrame.fromMatrix(Vector3.zero,V(0,1,0),V(-1,0,0),V(0,0,1)) end
local function fans() return CFrame.fromMatrix(Vector3.zero,V(0,1,0),V(0,0,-1),V(-1,0,0)) end
local ORI={server_board_basic={flat(),58},server_cpu_basic={flat(),52},server_cooler_basic={flat(),12},server_storage_basic={flat(),52},server_ram_basic={CFrame.fromMatrix(Vector3.zero,V(1,0,0),V(0,0,-1),V(0,1,0)),62},server_psu_basic={CFrame.fromMatrix(Vector3.zero,V(0,0,1),V(0,1,0),V(-1,0,0)),18}}
for _,k in {"basic","pro","elite"} do ORI["pc_ram_"..k]={flat(),-8} ORI["pc_gpu_"..k]={fans(),-10} ORI["pc_cpu_"..k]={flat(),k=="pro" and 14 or 48} end
local ACC={Basic="6ea8d8",Pro=AMBER,Elite=VIO}
-- puts a product so its lowest point rests at y and it is centred on x,z in frame f
local function show(parent,id,f,x,y,z,scale,tilt) local mo=T[id]:Clone() local cb=mo:FindFirstChild("srv_psu_cable") if cb then cb:Destroy() end mo.Name="Product_"..id mo:ScaleTo(scale) local o=ORI[id] local rot=A(rad(tilt or o[2]),0,0)*o[1] mo.Parent=parent
 local lo,hi=V(1,1,1)*1e6,V(1,1,1)*-1e6 mo:PivotTo(rot) for _,d in mo:GetDescendants() do if d:IsA("BasePart") then d.Anchored=true d.CanCollide=false d.CanTouch=false local s=d.Size/2 for i=0,7 do local w=d.CFrame*V(i%2<1 and s.X or -s.X,(i//2)%2<1 and s.Y or -s.Y,i<4 and s.Z or -s.Z) lo=lo:Min(w) hi=hi:Max(w) end end end
 mo:PivotTo(f*C(x-(lo.X+hi.X)/2,y-lo.Y,z-(lo.Z+hi.Z)/2)*rot) return mo,hi-lo end
local function tagplate(p,f,x,y,z,w,attr,id,name,price,acc) local q=part(p,"PriceTag",f*C(x,y,z)*A(rad(-32),0,0),V(w,.62,.08),"c4c1b8",nil,{CanCollide=false,CastShadow=false}) q:SetAttribute(attr,id) CS:AddTag(q,"PriceTag") part(p,"TagAccent",q.CFrame*C(-w/2+.05,0,.045),V(.1,.62,.02),acc,nil,deco)
 local sg=Instance.new("SurfaceGui") sg.Face=Enum.NormalId.Back sg.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud sg.PixelsPerStud=110 sg.LightInfluence=.3 sg.Parent=q for _,d in {{"NameText",name,.02,.46,"30343a",Enum.Font.GothamMedium},{"PriceText",price,.46,.5,"1f7a48",Enum.Font.GothamBlack}} do local t=Instance.new("TextLabel") t.Name=d[1] t.Text=d[2] t.BackgroundTransparency=1 t.Position=UDim2.fromScale(.12,d[3]) t.Size=UDim2.fromScale(.84,d[4]) t.TextColor3=H(d[5]) t.Font=d[6] t.TextScaled=true t.TextXAlignment=Enum.TextXAlignment.Left t.Parent=sg end end
local PC=require(game.ReplicatedStorage.Shared.PartsCatalog:Clone())
local out={}
-- printed retail boxes on the upper shelves
local function box(p,f,x,y,z,w,h,d,label,acc,k) local b=part(p,"Box",f*C(x,y+h/2,z)*A(0,rad(((k*37)%7)-3),0),V(w,h,d),k%3==1 and "e9e7e1" or "2a2e34",nil,{CanCollide=false}) part(p,"BoxBand",b.CFrame*C(0,-h*.28,.0),V(w+.02,h*.26,d+.02),acc,nil,deco) if label then text(b,Enum.NormalId.Back,label,k%3==1 and "2a2e34" or "ffffff",Enum.Font.GothamBold,50).Size=UDim2.fromScale(.86,.4) end end
local shelves=group("Shelves")
local function bay(angle,title,acc,items,boxLabel,opt) opt=opt or {} local f=pol(angle,21.7,.2)*A(0,rad(180),0) local w=opt.w or 7.8 local b=group(title:gsub("[^%w]",""),shelves)
 part(b,"BackPanel",f*C(0,4.7,-1.75),V(w,9.2,.2),"2e343b",M.WoodPlanks) for i=0,5 do part(b,"PanelGroove",f*C(0,3.6+i*.72,-1.63),V(w-.3,.07,.05),"1a1d21",nil,deco) end
 for _,s in {-1,1} do part(b,"Upright",f*C(s*(w/2-.1),4.7,-1.15),V(.2,9.2,1.3),"1d2025",M.Metal) end
 part(b,"Plinth",f*C(0,1.25,-.35),V(w-.3,2.1,2.4),"262b31",M.Metal) part(b,"ToeKick",f*C(0,.12,-.45),V(w-.7,.24,2.1),"121417",nil) part(b,"Counter",f*C(0,2.38,-.3),V(w,.18,2.8),"9c7750",M.Wood) part(b,"CounterLight",f*C(0,2.22,.92),V(w-.5,.07,.06),acc,M.Neon,deco)
 for i=-5,5 do part(b,"PlinthRib",f*C(i*(w-1)/11,1.2,.87),V(.09,1.7,.06),"3a4149",M.Metal,deco) end
 for i,y in {5.75,7.3} do part(b,"Shelf",f*C(0,y,-1.0),V(w-.4,.12,1.4),"9c7750",M.Wood,{CanCollide=false}) part(b,"ShelfLip",f*C(0,y,-.28),V(w-.4,.16,.05),"1d2025",M.Metal,deco) part(b,"ShelfLight",f*C(0,y-.08,-.4),V(w-.8,.04,.08),"fff3df",M.Neon,deco)
  if boxLabel then local bw,cnt=boxLabel[2],boxLabel[4] for k=1,cnt do box(b,f,(k-(cnt+1)/2)*(w-.9)/cnt,y+.06,-1.05,bw,boxLabel[3],.9,boxLabel[1],acc,k+i*2) end end end
 local hd=part(b,"DepartmentSign",f*C(0,9.05,-.95),V(w,1.15,.5),"14171b",M.Metal) part(b,"SignAccent",f*C(0,8.42,-.72),V(w,.09,.1),acc,M.Neon,deco) text(hd,Enum.NormalId.Back,title,"ffffff",Enum.Font.GothamBold,50)
 local lp=part(b,"BayLight",f*C(0,8.2,.2),V(w-2,.1,.3),"fff3df",M.Neon,deco) local sl=Instance.new("SpotLight") sl.Face=Enum.NormalId.Bottom sl.Angle=95 sl.Range=12 sl.Brightness=1 sl.Color=H("fff1dd") sl.Parent=lp
 for k,it in items do local x=(k-(#items+1)/2)*(w-.6)/#items local id=it[1] local tier=id and PC[id] and ACC[PC[id].tier] or acc if #items==1 then tier=acc end local pw=math.min((w-1.0)/#items-.15,3.4)
  part(b,"DisplayMat",f*C(x,2.52,-.4),V(pw,.1,1.9),"1b1e23",nil,{CanCollide=false}) part(b,"MatGlow",f*C(x,2.5,-.4),V(pw+.1,.06,2),tier,M.Neon,deco)
  if it.kit then local q=group("Product_kit",b) local zs={{"server_psu_basic",-1.7,-1.0,1.1},{"server_cooler_basic",-.1,-.95,1.3},{"server_board_basic",1.55,-1.0,1.1,70},{"server_cpu_basic",-1.0,.0,1.5},{"server_storage_basic",.0,.05,1.3},{"server_ram_basic",.9,.0,1.3},{"server_ram_basic",1.7,.05,1.3}} for _,z in zs do show(q,z[1],f,z[2]*1.05,2.58,z[3]+.1,z[4],z[5]) end local hit=part(q,"ShelfSpot",f*C(0,3.4,-.4),V(4.4,1.8,1.8),"ffffff",nil,{Transparency=1,CanCollide=false,CastShadow=false,CanQuery=false}) hit:SetAttribute("KitId",it.kit) CS:AddTag(hit,"PartsShelf") tagplate(b,f,x,2.2,1.2,3,"KitId",it.kit,"Complete Server Kit","$105",acc)
  elseif id then local mo,sz=show(b,id,f,x,2.58,-.45,it[2]) local hit=part(mo,"ShelfSpot",f*C(x,2.58+sz.Y/2,-.45),V(math.max(sz.X,.6),sz.Y,math.max(sz.Z,.6)),"ffffff",nil,{Transparency=1,CanCollide=false,CastShadow=false,CanQuery=false}) hit:SetAttribute("PartId",id) CS:AddTag(hit,"PartsShelf") tagplate(b,f,x,2.2,1.2,math.min(pw,2.6),"PartId",id,PC[id].name,"$"..PC[id].price,tier) end end
 return b,f end
bay(-40,"Server Kits",TEAL,{{kit="server_basic"}},{"SERVER KIT",2,1.15,3})
bay(-65,"Server Motherboards",TEAL,{{"server_board_basic",1.45}},{"SERVER BOARD",2,1.15,3})
bay(-90,"Server CPUs",TEAL,{{"server_cpu_basic",3}},{"SERVER CPU",.95,.95,5})
bay(-115,"CPU Coolers",TEAL,{{"server_cooler_basic",2.3}},{"COOLER",1.2,1.15,4})
bay(-140,"Server RAM",TEAL,{{"server_ram_basic",2.6}},{"RAM",1.3,.6,4})
bay(-165,"Server Storage",TEAL,{{"server_storage_basic",2.8}},{"500 GB",1.3,.7,4})
bay(165,"Power Supplies",TEAL,{{"server_psu_basic",1.7}},{"200 W",1.6,1.15,4})
bay(40,"PC RAM",AMBER,{{"pc_ram_basic",2.4},{"pc_ram_pro",2.4},{"pc_ram_elite",2.4}},{"RAM",1.3,.6,4})
bay(65,"PC CPUs",AMBER,{{"pc_cpu_basic",2.5},{"pc_cpu_pro",2.2}},{"CPU",.95,.95,5})
bay(90,"Graphics Cards",AMBER,{{"pc_gpu_basic",1.45},{"pc_gpu_pro",1.45},{"pc_gpu_elite",1.45}},{"GRAPHICS",1.9,1.1,3},{w=8.6})
local fx=old:FindFirstChild("StarterDisplays",true) or old
local function display(b,f,name,id,title,price,acc,scale) local d=(old:FindFirstChild(name,true)):Clone() d.Name=name d.Parent=b if scale then d:ScaleTo(scale) end local cf,sz=d:GetBoundingBox() local pv=d:GetPivot() d:PivotTo(f*A(0,rad(180),0)) cf,sz=d:GetBoundingBox() local want=(f*C(0,2.58+sz.Y/2,-.45)).Position d:PivotTo(d:GetPivot()+(want-cf.Position)) tagplate(b,f,0,2.2,1.2,2.6,"ItemId",id,title,price,acc) end
do local b,f=bay(115,"Networking",AMBER,{{}},{"SWITCH",1.7,.7,4}) display(b,f,"NetworkSwitchDisplay","network_switch","Network Switch","$60",AMBER) end
do local b,f=bay(140,"Power Strips",AMBER,{{}},{"POWER",1.7,.7,4}) display(b,f,"PowerOutletDisplay","power_outlet","Power Strip","",AMBER) end

---- centre stage: the two servers under the fan
local st=group("CenterStage") cyl(st,"StageStep",O*C(0,.45,0),6.2,.5,"1d2025",M.Metal) cyl(st,"StageGlow",O*C(0,.72,0),6.25,.07,"8fe9ff",M.Neon,deco) cyl(st,"Stage",O*C(0,1.35,0),5.2,1.5,"2e343b",M.Metal) cyl(st,"StageTop",O*C(0,2.2,0),5.45,.22,"9c7750",M.Wood) ring(st,"StageTrim",O*C(0,2.2,0),5.52,5.4,.26,"d8dce0",M.Metal,deco)
local pole=cyl(st,"StagePost",O*C(0,3.4,0),.55,2.4,"1d2025",M.Metal) cyl(st,"StagePostGlow",O*C(0,4.65,0),.6,.1,"8fe9ff",M.Neon,deco)
for _,q in {{"StarterServerDisplay","starter_server","Starter Server","$40",-90,TEAL},{"ServerChassisDisplay","server_chassis_basic","Empty Server Case","$15",90,TEAL}} do local f=O*A(0,rad(q[5]*.42),0)*C(0,2.3,2.9) local d=old:FindFirstChild(q[1],true):Clone() d.Name=q[1] d.Parent=st d:PivotTo(f*A(0,rad(180),0)*C(0,.16,0)) part(st,"ServerMat",f*C(0,.06,0),V(2.9,.12,3.1),"14171b",nil,{CanCollide=false}) tagplate(st,f,0,-.1,2.72,2.5,"ItemId",q[2],q[3],q[4],q[6]) end
local sl=part(st,"StageSpot",O*C(0,Ht-.6,0),V(2,.1,2),"ffffff",nil,{Transparency=1,CanCollide=false,CanQuery=false,CastShadow=false}) local s=Instance.new("SpotLight") s.Face=Enum.NormalId.Bottom s.Angle=80 s.Range=18 s.Brightness=2.5 s.Color=H("eaf6ff") s.Parent=sl
for i=0,5 do local p=part(sh,"HallLight",pol(i*60+30,14.5,Ht-1.5),V(.2,.2,.2),"ffffff",nil,{Transparency=1,CanCollide=false,CanQuery=false,CastShadow=false}) local l=Instance.new("PointLight") l.Range=20 l.Brightness=.85 l.Color=H("fff4e6") l.Parent=p end
-- floor traces lead from the door to each side's departments
for _,s in {-1,1} do local col=s<0 and TEAL or AMBER local ang={} for a=20,s<0 and 195 or 150,5 do table.insert(ang,a) end for _,a in ang do local q=pol(s*a,16.9,.215) part(sh,"FloorTrace",q,V(1.5,.03,.12),col,M.Neon,deco) end for _,a in (s<0 and {40,65,90,115,140,165,195} or {40,65,90,115,140}) do part(sh,"FloorTrace",pol(s*a,18,.215),V(.12,.03,2.2),col,M.Neon,deco) cyl(sh,"FloorPad",pol(s*a,19.2,.22),.28,.03,col,M.Neon,deco) end part(sh,"FloorTrace",pol(s*17,20.4,.215)*A(0,rad(s*-3),0),V(.12,.03,7.2),col,M.Neon,deco) end
-- posters by the windows
for _,q in {{-1,"BUILD YOUR\nOWN SERVER",TEAL},{1,"FASTER PC.\nBIGGER GAMES.",AMBER}} do local p=part(sh,"HangingBanner",pol(q[1]*24,17,10)*A(0,rad(180),0),V(3.6,2.2,.12),"14171b",nil,deco) part(sh,"BannerEdge",p.CFrame*C(0,-1.15,0),V(3.6,.1,.16),q[3],M.Neon,deco) text(p,Enum.NormalId.Back,q[2],"ffffff",Enum.Font.GothamBlack,50) text(p,Enum.NormalId.Front,q[2],"ffffff",Enum.Font.GothamBlack,50) for _,x in {-1.4,1.4} do part(sh,"BannerWire",p.CFrame*C(x,1.95,0),V(.04,1.7,.04),"8b9197",M.Metal,deco) end end

if old then for _,d in old:GetDescendants() do for _,t in d:GetTags() do d:RemoveTag(t) end end if not SS.RetiredArt:FindFirstChild("HardwareStore_box") then old.Name="HardwareStore_box" old.Parent=SS.RetiredArt else old:Destroy() end end
S.Name="HardwareStore" local n,tr=0,0 for _,d in S:GetDescendants() do if d:IsA("BasePart") then n+=1 end end return "parts "..n.." shelves "..#CS:GetTagged("PartsShelf").." displays "..#CS:GetTagged("StoreDisplay").." tags "..#CS:GetTagged("PriceTag")
