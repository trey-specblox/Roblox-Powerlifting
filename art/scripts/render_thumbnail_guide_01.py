import bpy,math,sys
from mathutils import Vector,Matrix
for o in list(bpy.data.objects):
    if o.type!="MESH" or o.name.startswith(("Bench","Safety")): bpy.data.objects.remove(o,do_unlink=True)
for s in ("Left","Right"): bpy.data.objects["HookPost_"+s].location.z+=0.35
M={}
def mat(n,c,r=.7,m=0):
    k=bpy.data.materials.new(n); k.use_nodes=True; b=next(x for x in k.node_tree.nodes if x.type=="BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value=(*c,1); b.inputs["Roughness"].default_value=r; b.inputs["Metallic"].default_value=m; M[n]=k
mat("skin",(.62,.33,.17)); mat("skin2",(.45,.22,.11)); mat("skin3",(.72,.45,.28)); mat("yel",(.85,.52,.02)); mat("blk",(.02,.02,.025)); mat("dk",(.05,.05,.06)); mat("red",(.55,.02,.02),.5); mat("st",(.6,.6,.62),.3,.9); mat("hair",(.015,.01,.01)); mat("floor",(.16,.16,.18)); mat("w",(.9,.9,.9)); mat("mouth",(.2,.01,.01))
def box(a,b,w,d,m,bev=.09,up=Vector((0,1,0))):
    a=Vector(a);b=Vector(b);z=(b-a);L=z.length;z.normalize(); x=up.cross(z)
    if x.length<.01: x=Vector((1,0,0))
    x.normalize(); y=z.cross(x)
    bpy.ops.mesh.primitive_cube_add(size=1); o=bpy.context.object; o.scale=(w,d,L); bpy.ops.object.transform_apply(scale=True)
    R=Matrix((x,y,z)).transposed().to_4x4(); o.matrix_world=Matrix.Translation((a+b)/2)@R
    mo=o.modifiers.new("b","BEVEL"); mo.width=bev; mo.segments=3; o.data.materials.append(M[m]); return o
def head(c,face,skin,hair,yell):
    c=Vector(c);f=Vector(face).normalized(); s=Vector((0,0,1)).cross(f)*-1
    o=box(c-Vector((0,0,.55)),c+Vector((0,0,.55)),1.12,1.05,skin,.28,up=f)
    box(c+Vector((0,0,.3))-f*.08,c+Vector((0,0,.75))-f*.08,1.26,1.14,hair,.2,up=f)
    for k in(-1,1):
        p=c+f*.53+s*k*.25+Vector((0,0,.08)); box(p-Vector((0,0,.07)),p+Vector((0,0,.07)),.2,.05,"blk",.01,up=f)
    p=c+f*.53-Vector((0,0,.28)); h=.17 if yell else .03; box(p-Vector((0,0,h)),p+Vector((0,0,h)),.4,.05,"mouth" if yell else "blk",.01,up=f)
Y=1.3 # lifter
def P(x,y,z): return (x,y+Y,z)
for s in(-1,1):
    box(P(s*1.62,-3.05,.0),P(s*1.62,-3.05,.5),1.05,1.7,"blk",.1)           # shoe
    box(P(s*1.62,-2.95,.4),P(s*1.75,-2.05,1.95),1.0,1.05,"skin")            # shin
    box(P(s*1.66,-2.75,1.2),P(s*1.76,-1.95,2.25),1.08,1.12,"blk")           # knee sleeve
    box(P(s*1.76,-1.85,1.98),P(s*.85,-3.4,1.75),1.12,1.12,"skin",up=Vector((0,0,1)))
    box(P(s*1.35,-2.55,1.9),P(s*.7,-3.5,1.75),1.18,1.18,"yel",up=Vector((0,0,1)))
    box(P(s*1.65,-2.75,3.75),P(s*2.0,-3.2,2.75),.95,.95,"blk")              # upper arm sleeve
    box(P(s*2.05,-3.15,2.7),P(s*2.05,-2.75,4.3),.92,.92,"skin")            # forearm+fist single block
    box(P(s*2.05,-3.02,3.2),P(s*2.05,-2.9,3.65),.98,.98,"blk",.04)
box(P(0,-3.35,1.55),P(0,-2.75,3.95),2.7,1.45,"yel",.12)
box(P(0,-3.18,2.15),P(0,-3.1,2.6),2.8,1.6,"blk",.06); box(P(0,-2.3,2.2),P(0,-2.24,2.52),.6,.12,"st",.02)
box(P(0,-2.95,3.5),P(0,-2.75,4.0),2.72,1.47,"blk",.12)
head(P(0,-2.35,4.72),(0,1,-.05),"skin","hair",False)
# bar: one smooth arc
k=.0175; by=-2.98+Y; bz=4.02
cu=bpy.data.curves.new("bar","CURVE"); cu.dimensions="3D"; cu.bevel_depth=.075; cu.bevel_resolution=6; sp=cu.splines.new("POLY"); n=60; sp.points.add(n)
f=lambda x:bz-k*x*x
for i in range(n+1):
    x=-5.0+10*i/n; sp.points[i].co=(x,by,f(x),1)
o=bpy.data.objects.new("bar",cu); bpy.context.collection.objects.link(o); cu.materials.append(M["st"])
def cyl(x,r,t,m):
    a=math.atan(-2*k*x); bpy.ops.mesh.primitive_cylinder_add(vertices=64,radius=r,depth=t,location=(x,by,f(x)),rotation=(0,math.pi/2-a,0)); o=bpy.context.object; o.data.materials.append(M[m]); mo=o.modifiers.new("b","BEVEL"); mo.width=min(.035,t*.3); mo.segments=2; mo.limit_method="ANGLE"
for s in(-1,1):
    cyl(s*3.12,.17,.12,"st")
    for i in range(8): cyl(s*(3.28+i*.18),1.06,.165,"red")
    cyl(s*4.75,.2,.2,"st")
def spot(c,face,skin,crouch,hands):
    c=Vector(c);f=Vector(face).normalized();s=Vector((0,0,1)).cross(f)*-1; U=Vector((0,0,1))
    hz=1.75 if crouch else 2.6; hip=c+U*hz-f*(.5 if crouch else 0); sh=hip+U*(1.95)+f*(.75 if crouch else .15)
    for q in(-1,1):
        ft=c+s*q*.75; kn=ft+U*(1.6 if crouch else 1.4)+f*(.55 if crouch else .1)
        box(ft-U*0,ft+U*.42,.95,1.4,"blk",.08,up=f); box(ft+U*.35,kn,.92,.95,skin,up=f); box(kn-U*.05,hip+s*q*.5,.98,1.0,"dk",up=f if not crouch else U)
        a=sh+s*q*1.45-U*.2; h=Vector(hands[(q+1)//2]); e=(a+h)/2-U*.35-f*.1
        box(a+U*.3,e,.88,.88,"blk",up=f if abs((e-a).normalized().dot(f))<.9 else U); box(e,h,.86,.86,skin,up=U if abs((h-e).normalized().z)<.9 else f)
    box(hip-U*.1,sh+U*.15,2.15,1.15,"blk",.12,up=f); head(sh+U*.85+f*.25,f,skin,"hair",True)
spot((-.15,-3.95,.55),(0,1,0),"skin2",False,[(-1.35,-1.4,3.3),(1.35,-1.4,3.3)])
for s,a,b in((-1,"skin3","skin"),(1,"skin","skin2")):
    spot((s*5.75,-.15,0),(-s,-.62,0),a,True,[(s*4.6,-.75,2.75)]*2 if 0 else ([(s*4.5,-1.25,2.5),(s*4.2,-.75,2.6)] ))
    spot((s*5.35,-3.9,0),(-s,.55,0),b,False,[(s*4.6,-2.4,2.9),(s*3.7,-2.7,2.8)])
bpy.ops.mesh.primitive_plane_add(size=80,location=(0,0,-.01)); bpy.context.object.data.materials.append(M["floor"])
sc=bpy.context.scene; w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; next(n for n in w.node_tree.nodes if n.type=="BACKGROUND").inputs[0].default_value=(.10,.10,.22,1)
def light(p,e,sz,c=(1,1,1)):
    l=bpy.data.lights.new("l","AREA"); l.energy=e; l.size=sz; l.color=c; o=bpy.data.objects.new("l",l); bpy.context.collection.objects.link(o); o.location=p; o.rotation_euler=(Vector((0,-1.5,2.5))-Vector(p)).to_track_quat("-Z","Y").to_euler()
light((3,10,9),1300,6); light((-5,9,3),500,4); light((-6,-9,8),1400,3); light((6,-9,8),1400,3)
cam=bpy.data.cameras.new("c"); co=bpy.data.objects.new("c",cam); bpy.context.collection.objects.link(co); sc.camera=co
sc.render.engine="CYCLES"; sc.cycles.samples=24; sc.cycles.use_denoising=True; sc.render.resolution_x=1280; sc.render.resolution_y=720; sc.view_settings.view_transform="Standard"
sc.render.use_freestyle=False
for n,ang,h in(("c",10,2.35),):
    r=math.radians(ang); d=12.5; t=Vector((.1,-1.2,2.8)); co.location=(d*math.sin(r),-1.2+d*math.cos(r),h); co.rotation_euler=(t-co.location).to_track_quat("-Z","Y").to_euler(); cam.lens=36*d/13.0
    sc.render.filepath=sys.argv[-1]+f"/guide_{n}.png"; bpy.ops.render.render(write_still=True)
