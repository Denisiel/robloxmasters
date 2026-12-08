local C=require(game.StarterPlayer.StarterPlayerScripts.Client.Climb.Collision)
local folder=Instance.new("Folder");folder.Name="CollisionRegression";folder.Parent=workspace
local function part(name,size,pos)
 local p=Instance.new("Part");p.Name=name;p.Size=size;p.Position=pos;p.Anchored=true;p.CanCollide=true;p.Parent=folder;return p
end
local o=Vector3.new(1000,100,1000)
local wall=part("Wall",Vector3.new(2,20,30),o+Vector3.new(5,0,0))
local rp=RaycastParams.new();rp.FilterType=Enum.RaycastFilterType.Include;rp.FilterDescendantsInstances={folder};rp.RespectCanCollide=true
local size=Vector3.new(2.2,5.6,2.2)
local straight=C.move(o,Vector3.new(20,0,0),size,rp,.06,.5)
assert(straight.X<o.X+2.9,"wall penetration")
local slide=C.move(o,Vector3.new(10,0,8),size,rp,.06,.5)
assert(slide.X<o.X+2.9 and slide.Z>o.Z+2,"no wall slide")
local ceiling=part("Ceiling",Vector3.new(30,2,30),o+Vector3.new(0,6,0))
local up=C.move(o,Vector3.new(0,20,0),size,rp,.06,.5)
assert(up.Y<o.Y+2.2,"ceiling penetration")
local corner=part("Corner",Vector3.new(30,20,2),o+Vector3.new(0,0,6))
local c=C.move(o,Vector3.new(20,0,20),size,rp,.06,.5)
assert(c.X<o.X+2.9 and c.Z<o.Z+3.9,"corner penetration")
wall.CanCollide=false;corner.CanCollide=false
local free=C.move(o,Vector3.new(10,0,0),size,rp,.06,.5)
assert((free-(o+Vector3.new(10,0,0))).Magnitude<.001,"noncollidable blocks motion")
folder:Destroy()
return "PASS: wall, diagonal slide, ceiling, corner, noncollidable geometry"
