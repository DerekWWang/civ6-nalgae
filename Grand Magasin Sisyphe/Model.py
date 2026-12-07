"""Build the Grand Magasin Sisyphe display and map meshes from the same architecture."""
import bpy, math, random
from mathutils import Vector
from pathlib import Path
from math import sin,cos,pi
from PIL import Image,ImageDraw
base=Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
palette=[('Porcelain',(251,251,251)),('Pale stone',(227,227,227)),('Enamel',(255,255,255)),('Opal',(245,245,245)),('Steel',(212,212,212)),('Plaster',(247,247,247)),('Roof',(239,239,239)),('Paving',(227,227,227)),('Recessed glazing',(184,186,187)),('Shadow',(156,157,158))]
im=Image.new('RGB',(512,256));ran=random.Random(704)
for i,(label,rgb) in enumerate(palette):
 ox=(i%5)*100;oy=(i//5)*128
 for y in range(128):
  for x in range(100):
   stone=i in (0,1,7);grain=ran.gauss(0,.85)+(1.2*sin(x/17+y/41));fac=1-.034*y/128
   if stone and (y%32==0 or (x+(y//32%2)*35)%69==0):grain-=5
   if i in (3,8):fac=1.05-.12*y/128+.03*sin((x+y)/12)
   im.putpixel((ox+x,oy+y),tuple(max(0,min(255,int(v*fac+grain))) for v in rgb))
texpath=base/'Facade.png';im.save(texpath)
mat=bpy.data.materials.new('MagasinFacade');mat.use_nodes=True;img=bpy.data.images.load(str(texpath));img.pack();node=mat.node_tree.nodes.new('ShaderNodeTexImage');node.image=img;sh=mat.node_tree.nodes.get('Principled BSDF');mat.node_tree.links.new(node.outputs['Color'],sh.inputs['Base Color']);sh.inputs['Roughness'].default_value=.78
verts=[];faces=[];channels=[];stages=[];stage=0
def face(points,col):
 start=len(verts);verts.extend(points);faces.append(tuple(range(start,len(verts))));channels.append(col);stages.extend([stage]*len(points))
def box(x,y,z,w,d,h,col,angle=0):
 p=[(x+a*w/2*cos(angle)-b*d/2*sin(angle),y+a*w/2*sin(angle)+b*d/2*cos(angle),z+c*h) for c in (0,1) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
 for ids in [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:face([p[i] for i in ids],col)
def cyl(x,y,z,r,h,col,n=24,r2=None):
 top=r if r2 is None else r2
 a=[(x+r*cos(2*pi*i/n),y+r*sin(2*pi*i/n),z) for i in range(n)]
 b=[(x+top*cos(2*pi*i/n),y+top*sin(2*pi*i/n),z+h) for i in range(n)]
 face(a[::-1],col);face(b,col)
 for i in range(n):j=(i+1)%n;face([a[i],a[j],b[j],b[i]],col)
# Walled precinct with a civic avenue facing the front gate.
def terrace(x, y, z, w, d, h, cut, material):
    outline=[(-w/2+cut,-d/2),(w/2-cut,-d/2),(w/2,-d/2+cut),(w/2,d/2-cut),
             (w/2-cut,d/2),(-w/2+cut,d/2),(-w/2,d/2-cut),(-w/2,-d/2+cut)]
    bottom=[(x+u,y+v,z) for u,v in outline]
    top=[(u,v,z+h) for u,v,_ in bottom]
    face(bottom[::-1],material)
    face(top,material)
    for i in range(8):
        j=(i+1)%8
        face([bottom[i],bottom[j],top[j],top[i]],material)

def hall(x,y,width,depth,floors):
    # Continuous recessed galleries sit between white slabs. Tall piers cast their own shadows.
    z=.22
    terrace(x,y,z,width+.13,depth+.13,.13,.14,7)
    for floor in range(floors):
        level=z+.13+floor*.23
        terrace(x,y,level,width-.08,depth-.08,.20,.13,8)
        terrace(x,y,level+.15,width,depth,.08,.14,0)
    height=floors*.23
    for sign in (-1,1):
        count=max(3,round(width/.23))
        for k in range(count):
            xx=x+(k/(count-1)-.5)*(width-.33)
            box(xx,y+sign*(depth/2-.012),z+.13,.047,.10,height,0)
        count=max(3,round(depth/.23))
        for k in range(count):
            yy=y+(k/(count-1)-.5)*(depth-.33)
            box(x+sign*(width/2-.012),yy,z+.13,.10,.047,height,0)
    roof=z+.13+height
    terrace(x,y,roof,width+.07,depth+.07,.09,.15,2)
    terrace(x,y,roof+.09,width-.16,depth-.16,.08,.10,7)
    terrace(x,y,roof+.17,width*.60,depth*.61,.12,.09,0)
    for row in range(3):
        box(x+(row-1)*width*.16,y,roof+.29,.022,depth*.41,.025,7)

def arc_gallery(side):
    # Two curved public wings frame the forecourt. Open bays separate the upper floor and arcade.
    cx,cy=side*1.48,-1.58
    def curve(angle,radius,z):
        return (cx+side*(.98+radius)*cos(angle),cy+(.88+radius)*sin(angle),z)
    for k in range(14):
        a=(-151+8*k)*pi/180
        b=a+8*pi/180
        for level,thickness,depth,material in [(.22,.10,.56,7),(.72,.11,.54,0),(.83,.21,.42,8),(1.04,.10,.54,0)]:
            bottom=[curve(a,-depth/2,level),curve(a,depth/2,level),curve(b,depth/2,level),curve(b,-depth/2,level)]
            if side<0:bottom.reverse()
            top=[(x,y,z+thickness) for x,y,z in bottom]
            face(top,material)
            face(bottom[::-1],material)
            for j in range(4):
                end=j in (0,2)
                if not end or k in (0,13):
                    n=(j+1)%4
                    face([bottom[j],bottom[n],top[n],top[j]],material)
        mid=(a+b)/2
        for radius in (-.19,.19):
            x,y,z=curve(mid,radius,.32)
            box(x,y,z,.046,.055,.42,0,side*(mid+pi/2))

terrace(0,0,-.08,7.15,5.82,.20,.70,7)
terrace(0,0,.12,7.02,5.70,.10,.68,0)
for level in range(6):
    box(0,-2.76+level*.092,.215,1.35-level*.038,.28,.021+level*.025,0)
for side in (-1,1):
    for i in range(7):
        box(side*(.45+i*.065),-1.47,.224,.022,1.57,.012,7)
    for y in (-1.90,-1.32,-.74):
        cyl(side*.77,y,.22,.10,.06,7,16)
        cyl(side*.77,y,.28,.042,.32,0,12,.027)
    hall(side*2.72,-.65,1.03,1.87,4)
    hall(side*2.51,1.30,1.22,1.50,6)
    hall(side*1.05,2.03,1.23,.97,4)
    arc_gallery(side)
# The long raised transverse promenade spans the gaps between the annexes.
stage=1
for side in (-1,1):
    for yy in (.40,1.18):
        box(side*1.57,yy,1.01,1.55,.29,.095,7)
        for k in (-1,1):
            box(side*1.57,yy+k*.124,1.105,1.55,.038,.11,0)
        for x in (1.05,1.93):
            box(side*x,yy,.22,.075,.19,.80,0)
    hall(side*1.39,-.46,.86,1.14,6)
    hall(side*1.29,1.0,.83,.86,8)
# Concentric plinth and broad steps at the foot of the central tower.
for k in range(5):
    terrace(0,.08,.22+k*.117,2.13-k*.115,2.04-k*.115,.117,.27,0 if k%2==0 else 7)
stage=2
# The tower is a single rectilinear volume. Broad white piers frame recessed
# ribbons of glazing, with a shorter service block set back along its rear edge.
def office_block(x, y, z, w, d, h, floors):
    terrace(x,y,z,w,d,h,.045,0)
    pitch=(h-.52)/floors
    for i in range(floors):
        sill=z+.22+i*pitch
        for side in (-1,1):
            box(x-.05,y+side*d/2,sill,w*.72,.016,pitch*.55,8)
            box(x+side*w/2,y+.045,sill,.016,d*.70,pitch*.55,8)
    # A continuous recessed strip under the cap makes the flat roof readable on the map.
    terrace(x,y,z+h,w-.05,d-.05,.075,.035,8)
    terrace(x,y,z+h+.075,w+.018,d+.018,.105,.045,0)
    box(x,y,z+h+.18,w-.16,d-.16,.012,7)
    for side in (-1,1):
        box(x,y+side*(d/2-.035),z+h+.18,w-.09,.042,.046,0)
        box(x+side*(w/2-.035),y,z+h+.18,.042,d-.12,.046,0)

office_block(-.13,.02,.805,1.60,1.28,7.08,32)
office_block(.65,.32,.805,.55,1.05,4.64,21)
# A low entrance canopy projects across the podium toward the main avenue.
# Monumental portal and three recessed entrance doors facing the avenue.
terrace(0,-.75,.24,1.17,.53,.36,.09,7)
box(0,-.81,.60,.88,.22,.91,8)
for x in (-.39,-.125,.125,.39):
    box(x,-.958,.60,.066,.16,.92,0)
box(0,-.93,1.52,1.05,.31,.11,0)

mesh=bpy.data.meshes.new('SisypheStonework');mesh.from_pydata(verts,[],faces);mesh.materials.append(mat);mesh.update();uv=mesh.uv_layers.new(name='FacadeUV')
for poly,chan in zip(mesh.polygons,channels):
 x=(chan%5)*100;y=(chan//5)*128;n=len(poly.loop_indices)
 for j,idx in enumerate(poly.loop_indices):
  u,v=[(.04,.05),(.96,.05),(.96,.95),(.04,.95)][j] if n==4 else (.5+.45*cos(j*2*pi/n),.5+.45*sin(j*2*pi/n))
  uv.data[idx].uv=((x+u*100)/512,1-(y+(1-v)*128)/256)
ob=bpy.data.objects.new('GrandMagasinSisyphe',mesh);bpy.context.collection.objects.link(ob);bpy.context.view_layer.objects.active=ob;ob.select_set(True)
bpy.context.preferences.filepaths.save_version=0;bpy.ops.wm.save_as_mainfile(filepath=str(base/'Grand Magasin Sisyphe.blend'))
bpy.ops.export_scene.gltf(filepath=str(base/'Grand Magasin Sisyphe.glb'),export_format='GLB',use_selection=True)
# Firaxis games use centimeters. A worked hex is about the size of a whole district.
bpy.ops.export_scene.fbx(filepath=str(base/'GrandMagasinSisyphe.fbx'),use_selection=True,global_scale=.203,apply_unit_scale=True,axis_forward='-Z',axis_up='Y',add_leaf_bones=False,bake_anim=False,use_triangles=True)
# Render the same geometry used by the map package. The construction view exposes the steel frame.
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=28;scene.cycles.use_denoising=True;scene.render.resolution_x=scene.render.resolution_y=896;scene.render.resolution_percentage=100;scene.render.film_transparent=True
scene.world=bpy.data.worlds.new('Daylight');scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.82,.84,.86,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.65
def aim(obj,point):obj.rotation_euler=(Vector(point)-obj.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(8.2,-14.4,9.6));cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=10.1;aim(cam,(0,0,3.68));scene.camera=cam
for loc,watts,size in [((-3,-5,8),680,5),((5,3,6),550,4)]:
 bpy.ops.object.light_add(type='AREA',location=loc);light=bpy.context.object;light.data.energy=watts;light.data.shape='DISK';light.data.size=size;aim(light,(0,0,1.1))
def render(name):
 scene.render.filepath=str(base/(name+'.png'));bpy.ops.render.render(write_still=True)
render('Completed')
import bmesh
bm=bmesh.new();bm.from_mesh(mesh);bm.verts.ensure_lookup_table()
bmesh.ops.delete(bm,geom=[v for v in bm.verts if stages[v.index]>0],context='VERTS');bm.to_mesh(mesh);bm.free()
def beam(start,end,width,color):
 mid=(Vector(start)+Vector(end))*.5;axis=Vector(end)-Vector(start)
 bpy.ops.mesh.primitive_cube_add(size=1,location=mid);part=bpy.context.object;part.name='Frame'
 part.rotation_euler=axis.to_track_quat('Z','Y').to_euler();part.scale=(width,width,axis.length)
 m=bpy.data.materials.get(color)
 if not m:
  m=bpy.data.materials.new(color);m.diffuse_color=(.21,.16,.105,1) if color=='Shuttering' else (.14,.17,.18,1);m.use_nodes=True;m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=m.diffuse_color
 part.data.materials.append(m)
for z in (.24,1.04,1.84,2.64):
    for x in (-.57,.57):
        for y in (-.49,.65):
            beam((x,y,z),(x,y,z+.80),.058,'Girder')
        beam((x,-.49,z+.78),(x,.65,z+.78),.065,'Girder')
        beam((x,-.49,z),(x,.65,z+.78),.037,'Girder')
    for y in (-.49,.65):
        beam((-.57,y,z+.78),(.57,y,z+.78),.065,'Girder')
    for k in range(5):
        beam((-.59,-.47+.25*k,z+.75),(.59,-.47+.25*k,z+.75),.075,'Shuttering')
bpy.ops.object.select_all(action='DESELECT')
for o in scene.objects:
 if o.type=='MESH':o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(base/'Grand Magasin Sisyphe Construction.glb'),use_selection=True)
render('Construction')

