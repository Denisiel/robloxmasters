local Edge = require("../../src/Shared/Climb/EdgeGrip")
return function(T)
 T.test("обхват балки и столба, но не стены", function()
  T.eq(Edge.isNarrow(vector.create(20,1,1),1.3),true)
  T.eq(Edge.isNarrow(vector.create(1,20,1),1.3),true)
  T.eq(Edge.isNarrow(vector.create(20,20,0.2),1.3),false)
  T.eq(Edge.isNarrow(vector.create(2,2,2),1.3),false)
  T.eq(Edge.isNarrow(vector.create(1.3,20,1.3),1.3),true)
 end)
 local v = vector.create
 local size = v(10,2,10)
 local function find(p,up,normal) return Edge.find(p,size,up or 1,normal or 0,1,0.9961947) end
 T.test("верхний край и наружная нормаль",function() local p,n=find(v(4.5,1,0),1,1);T.eq(p,v(5,1,0));T.eq(n,v(1,0,0)) end)
 T.test("середина площадки не доступна",function() T.eq(find(v(0,1,0),1,1),nil) end)
 T.test("середина высокой стены не доступна",function() T.eq(Edge.find(v(5,0,0),v(10,20,10),1,0,1,0.9961947),nil) end)
 T.test("край доступен сбоку",function() local p=find(v(5,0.5,0));T.eq(p,v(5,1,0)) end)
 T.test("низ и наклонная поверхность запрещены",function() T.eq(find(v(5,-1,0),1,-1),nil);T.eq(find(v(5,1,0),0.9,1),nil) end)
 T.test("все четыре края доступны",function() for _,p in {v(5,1,0),v(-5,1,0),v(0,1,5),v(0,1,-5)} do T.eq(find(p,1,1),p) end end)
end
