-- Run in Studio in Edit mode (command bar or the Studio connector). Not game code: Rojo does not sync this folder.
-- Builds ReplicatedStorage.CablePlugs: Ethernet, PowerWall, PowerMachine. -Z points out of the socket.
local folder=game.ReplicatedStorage:FindFirstChild("CablePlugs") if folder then folder:Destroy() end
folder=Instance.new("Folder") folder.Name="CablePlugs"
local C=function(h) return Color3.fromHex(h) end
local parts
local function add(size,cf,col,shape) local p=Instance.new("Part") p.Anchored=true p.Size=size p.CFrame=cf p.Color=C(col) p.Material=Enum.Material.SmoothPlastic p.TopSurface=0 p.BottomSurface=0 if shape then p.Shape=shape end p.Parent=workspace table.insert(parts,p) return p end
local Z=CFrame.Angles(0,math.rad(90),0) -- cylinders along Z
local function cyl(x,y,z0,z1,d,col) return add(Vector3.new(math.abs(z1-z0),d,d),CFrame.new(x,y,(z0+z1)/2)*Z,col,Enum.PartType.Cylinder) end
local function box(x,y,z0,z1,w,h,col) return add(Vector3.new(w,h,math.abs(z1-z0)),CFrame.new(x,y,(z0+z1)/2),col) end
-- rounded bar along Z
local function bar(x,y,z0,z1,w,h,r,col) box(x,y,z0,z1,w-2*r,h,col) box(x,y,z0,z1,w,h-2*r,col) for _,s in {-1,1} do for _,t in {-1,1} do cyl(x+s*(w/2-r),y+t*(h/2-r),z0,z1,2*r,col) end end end
local function taper(z0,z1,w0,h0,w1,h1,r,col,n) for i=0,n-1 do local t=i/(n-1) local a=z0+(z1-z0)*i/n bar(0,0,a,a+(z1-z0)/n*1.05,w0+(w1-w0)*t,h0+(h1-h0)*t,math.min(r,(h0+(h1-h0)*t)*.45),col) end end
local function relief(z0,z1,d0,d1,n,col) cyl(0,0,z0,z1,d1*.86,col) for i=0,n-1 do local t=i/(n-1) local a=z0+(z1-z0)*(i+.12)/n cyl(0,0,a,a+(z1-z0)/n*.62,d0+(d1-d0)*t,col) end end
local function finish(model,name,refl,tr,mat) local base=table.remove(parts,1) local u=#parts>0 and base:UnionAsync(parts,Enum.CollisionFidelity.Box,Enum.RenderFidelity.Precise) or base:Clone() u.Name=name u.UsePartColor=false u.Anchored=true u.CanCollide=false u.CanQuery=false u.CanTouch=false u.SmoothingAngle=40 u.Material=mat or Enum.Material.SmoothPlastic u.Reflectance=refl or 0 u.Transparency=tr or 0 u.Parent=model base:Destroy() for _,p in parts do p:Destroy() end parts={} end
local function model(name) parts={} local m=Instance.new("Model") m.Name=name m.WorldPivot=CFrame.identity m.Parent=folder return m end

local e=model("Ethernet") local blue,dark="2f8fe0","2272ba"
bar(0,0,.07,-.13,.118,.088,.008,"d7e6f2") box(0,.056,.05,-.02,.05,.012,"d7e6f2") add(Vector3.new(.034,.009,.2),CFrame.new(0,.068,-.05)*CFrame.Angles(math.rad(9),0,0),"e4eff8")
finish(e,"Clear",.05,.35)
for i=1,8 do box(-.042+(i-1)*.012,-.036,.0715,.02,.006,.024,"e0b04a") end finish(e,"Contacts",.25,0,Enum.Material.Metal)
bar(0,0,-.115,-.22,.14,.108,.025,blue) taper(-.22,-.29,.132,.102,.09,.084,.03,blue,5) relief(-.29,-.42,.092,.076,5,blue)
for _,s in {-1,1} do box(s*.02,.062,-.12,-.2,.01,.03,blue) for i=0,3 do box(s*.0705,0,-.135-i*.02,-.144-i*.02,.006,.07,dark) end end finish(e,"Boot")

local p=model("PowerMachine") local blk,lit="1b1c1f","2a2c30"
bar(0,0,.06,-.02,.2,.128,.02,blk) bar(0,0,0,-.19,.232,.166,.035,blk) taper(-.19,-.28,.21,.15,.12,.112,.05,blk,6) relief(-.28,-.42,.125,.102,5,blk)
for _,s in {-1,1} do for i=0,4 do box(s*.115,0,-.06-i*.024,-.071-i*.024,.012,.09,lit) end end box(0,.083,-.05,-.15,.1,.006,lit) finish(p,"Body")

local w=model("PowerWall")
bar(0,0,0,-.05,.25,.27,.06,blk) taper(-.05,-.2,.236,.25,.17,.18,.06,blk,7) taper(-.2,-.28,.16,.16,.12,.12,.05,blk,5) relief(-.28,-.42,.125,.102,5,blk)
for _,s in {-1,1} do for i=0,3 do box(s*(.113-i*.006),0,-.06-i*.026,-.072-i*.026,.02,.12,lit) end end finish(w,"Body")
for _,s in {-1,1} do box(s*.045,.03,.09,-.01,.014,.06,"c9ced4") end cyl(0,-.05,.1,-.01,.036,"c9ced4") finish(w,"Prongs",.2,0,Enum.Material.Metal)
folder.Parent=game.ReplicatedStorage
