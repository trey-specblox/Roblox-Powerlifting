"""The bench thumbnail's guide: our own ComboRack_02 at bench height, a block lifter, the bar just in front of its rests."""
import bpy,math,sys
from mathutils import Vector,Matrix
for o in list(bpy.data.objects):
    if o.type!="MESH" : bpy.data.objects.remove(o,do_unlink=True)
for s in ("Left","Right"): bpy.data.objects["HookPost_"+s].location.z-=0.60
M={}
def mat(n,c,r=.7,m=0):
    k=bpy.data.materials.new(n); k.use_nodes=True; b=next(x for x in k.node_tree.nodes if x.type=="BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value=(*c,1); b.inputs["Roughness"].default_value=r; b.inputs["Metallic"].default_value=m; M[n]=k
mat("skin",(.62,.33,.17)); mat("skin2",(.45,.22,.11)); mat("skin3",(.72,.45,.28)); mat("yel",(.85,.52,.02)); mat("blk",(.02,.02,.025)); mat("dk",(.05,.05,.06)); mat("red",(.55,.02,.02),.5); mat("st",(.6,.6,.62),.3,.9); mat("hair",(.015,.01,.01)); mat("floor",(.02,.10,.55)); mat("blue",(.02,.12,.65)); mat("org",(.75,.16,.02)); mat("w",(.9,.9,.9)); mat("mouth",(.2,.01,.01))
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

U=Vector((0,0,1)); D=Vector((0,-1,0))
BAR=Vector((0,-1.45,3.22))
box((0,-.75,1.85),(0,-2.55,1.80),2.7,1.35,"blue",.14,up=U)             # torso, lying, head toward +y
box((0,-2.15,1.80),(0,-2.55,1.78),2.8,1.45,"blk",.08,up=U)
box((0,-2.30,2.50),(0,-2.42,2.50),.6,.10,"st",.02,up=U)
box((0,-2.50,1.75),(0,-3.25,1.68),2.3,1.25,"blue",.12,up=U)
for s in(-1,1):
    box((s*.75,-3.0,1.72),(s*1.55,-4.25,2.0),1.1,1.1,"blue",.1,up=U)
    box((s*1.40,-3.95,1.95),(s*1.65,-4.45,2.0),1.05,1.05,"skin",.1,up=U)
    box((s*1.65,-4.35,2.15),(s*1.70,-4.35,.4),1.0,1.0,"skin")
    box((s*1.70,-4.55,.0),(s*1.70,-4.55,.45),1.05,1.65,"w",.1)
    box((s*1.15,-.98,1.95),(s*2.05,-1.40,1.92),.92,.92,"w",.1,up=U)    # upper arm, out to the elbow
    box((s*2.05,-1.43,1.60),(s*2.05,-1.45,3.42),.88,.88,"skin",.1)      # forearm and fist, straight up under the bar
    box((s*2.05,-1.45,2.62),(s*2.05,-1.45,2.98),.94,.94,"blk",.04)
# head on the pad, face up
c=Vector((0,-.10,1.88)); box(c+Vector((0,-.55,0)),c+Vector((0,.5,0)),1.12,1.05,"skin",.25,up=U)
box(c+Vector((0,.15,-.02)),c+Vector((0,.68,-.02)),1.26,1.16,"org",.2,up=U)
for q in(-1,1): box(c+Vector((q*.25,.02,.54)),c+Vector((q*.25,-.08,.54)),.24,.05,"blk",.01,up=U)
box(c+Vector((0,-.27,.54)),c+Vector((0,-.40,.54)),.55,.05,"w",.01,up=U)
# bar: one smooth arc
k=.003; by=BAR.y; bz=BAR.z
cu=bpy.data.curves.new("bar","CURVE"); cu.dimensions="3D"; cu.bevel_depth=.075; cu.bevel_resolution=6; sp=cu.splines.new("POLY"); n=60; sp.points.add(n)
f=lambda x:bz-k*x*x
for i in range(n+1):
    x=-5.3+10.6*i/n; sp.points[i].co=(x,by,f(x),1)
o=bpy.data.objects.new("bar",cu); bpy.context.collection.objects.link(o); cu.materials.append(M["st"])
def cyl(x,r,t,m):
    a=math.atan(-2*k*x); bpy.ops.mesh.primitive_cylinder_add(vertices=64,radius=r,depth=t,location=(x,by,f(x)),rotation=(0,math.pi/2-a,0)); o=bpy.context.object; o.data.materials.append(M[m]); mo=o.modifiers.new("b","BEVEL"); mo.width=min(.035,t*.3); mo.segments=2; mo.limit_method="ANGLE"
for s in(-1,1):
    cyl(s*3.30,.17,.12,"st")
    for i in range(8): cyl(s*(3.46+i*.18),1.06,.165,"red")
    cyl(s*4.95,.2,.2,"st")
def spot(c,face,skin,crouch,hands):
    c=Vector(c);f=Vector(face).normalized();s=Vector((0,0,1)).cross(f)*-1; U=Vector((0,0,1))
    hz=1.75 if crouch else 2.6; hip=c+U*hz-f*(.5 if crouch else 0); sh=hip+U*(1.95)+f*(.75 if crouch else .15)
    for q in(-1,1):
        ft=c+s*q*.75; kn=ft+U*(1.6 if crouch else 1.4)+f*(.55 if crouch else .1)
        box(ft-U*0,ft+U*.42,.95,1.4,"blk",.08,up=f); box(ft+U*.35,kn,.92,.95,skin,up=f); box(kn-U*.05,hip+s*q*.5,.98,1.0,"dk",up=f if not crouch else U)
        a=sh+s*q*1.45-U*.2; h=Vector(hands[(q+1)//2]); e=(a+h)/2-U*.35-f*.1
        box(a+U*.3,e,.88,.88,"blk",up=f if abs((e-a).normalized().dot(f))<.9 else U); box(e,h,.86,.86,skin,up=U if abs((h-e).normalized().z)<.9 else f)
    box(hip-U*.1,sh+U*.15,2.15,1.15,"blk",.12,up=f); head(sh+U*.85+f*.25,f,skin,"hair",True)

(sys.argv[-2]=="mid") and spot((0,2.1,.0),(0,-1,0),"skin2",False,[(1.0,.35,3.15),(-1.0,.35,3.15)])
spot((-6.6,-.4,0),(1,-.25,0),"skin3",True,[(-5.1,-1.5,2.45),(-4.7,-.9,2.35)])
spot((6.6,.3,0),(-1,-.35,0),"skin2",True,[(5.1,-.9,2.35),(4.9,-1.7,2.45)])
bpy.ops.mesh.primitive_plane_add(size=80,location=(0,0,-.01)); bpy.context.object.data.materials.append(M["floor"])
sc=bpy.context.scene; w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; next(n for n in w.node_tree.nodes if n.type=="BACKGROUND").inputs[0].default_value=(.10,.10,.22,1)
def light(p,e,sz,c=(1,1,1)):
    l=bpy.data.lights.new("l","AREA"); l.energy=e; l.size=sz; l.color=c; o=bpy.data.objects.new("l",l); bpy.context.collection.objects.link(o); o.location=p; o.rotation_euler=(Vector((0,-1.5,2.5))-Vector(p)).to_track_quat("-Z","Y").to_euler()
light((3,-12,9),1300,6); light((-6,-11,4),500,4); light((-6,8,8),1400,3); light((6,8,8),1400,3)
cam=bpy.data.cameras.new("c"); co=bpy.data.objects.new("c",cam); bpy.context.collection.objects.link(co); sc.camera=co
sc.render.engine="CYCLES"; sc.cycles.samples=8; sc.cycles.use_denoising=True; sc.render.resolution_x=1280; sc.render.resolution_y=720; sc.view_settings.view_transform="Standard"
sc.render.use_freestyle=False

for n,ang,h,d,tx,ty,tz,wd in(("bench_a",176,7.2,12.5,0,-1.7,2.3,12.6),("bench_b",22,6.2,12.0,0,-.9,2.2,12.4)):
    r=math.radians(ang); t=Vector((tx,ty,tz)); co.location=(t.x+d*math.sin(r),t.y+d*math.cos(r),h); co.rotation_euler=(t-co.location).to_track_quat("-Z","Y").to_euler(); cam.lens=36*d/wd
    sc.render.filepath=sys.argv[-1]+f"/guide_{n}.png"; bpy.ops.render.render(write_still=True)
