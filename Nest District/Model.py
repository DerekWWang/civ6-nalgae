"""Build, pack and render the same textured mesh exported to the Civ VI landmark cooker."""
from pathlib import Path
import math
import random
import bpy
from mathutils import Vector
from PIL import Image, ImageDraw

out = Path(__file__).resolve().parent
rng = random.Random(118)
atlas = Image.new("RGB", (2048, 1024))
draw = ImageDraw.Draw(atlas)
emission = Image.new("RGB", atlas.size)
lights = ImageDraw.Draw(emission)
lighting_rng = random.Random(712)
# Eight elevations share one map material. Rows correspond to floors, so a bay
# keeps the same scale on a five-storey shop block and on an office tower.
styles = [
    ((61,73,77),(94,133,141),(175,174,151)), ((54,67,75),(95,112,135),(187,182,164)),
    ((142,122,102),(78,103,104),(204,183,149)), ((93,105,107),(127,157,154),(195,201,187)),
    ((140,90,73),(74,88,92),(185,141,113)), ((162,153,125),(84,106,110),(199,192,166)),
    ((68,85,84),(113,153,148),(171,179,162)), ((104,106,97),(117,128,128),(172,167,144))]
for style,(frame,glass,stone) in enumerate(styles):
    x=128*style
    draw.rectangle((x,0,x+127,960),fill=frame)
    for row in range(60):
        y=row*16
        for col in range(8):
            a=x+col*16
            lit=rng.random()<(.29 if style in (0,1,6) else .19)
            # Adjacent occupied offices read as a strip at the game's map zoom.
            office = style in (0,1,3,6)
            lit |= office and (row+style)%6==2 and (col+style)%8<6
            delta=rng.randrange(-14,17)
            warm = not office or (row+style)%4==0
            lamp = lighting_rng.choice(((255,202,125),(255,220,159),(247,172,99)) if warm
                                       else ((154,208,227),(185,231,237),(202,222,215)))
            color=tuple((v+g)//2 for v,g in zip(lamp,glass)) if lit else tuple(v+delta for v in glass)
            inset=2 if style in (0,1,3,6) else 4
            draw.rectangle((a+inset,y+2,a+15-inset,y+11),fill=color)
            if lit:
                lights.rectangle((a+inset,y+2,a+15-inset,y+11),fill=lamp)
            draw.line((a+inset,y+3,a+14-inset,y+3),fill=tuple(min(255,v+14) for v in color))
            if style in (0,1,3,6):
                draw.line((a,y,a,y+15),fill=stone)
                draw.line((a+8,y+2,a+8,y+11),fill=frame)
                lights.line((a+8,y+2,a+8,y+11),fill="black")
            elif (row+col)%5==0:draw.rectangle((a+11,y+12,a+14,y+14),fill=(164,159,140))
        draw.line((x,y+13,x+127,y+13),fill=stone if style in (2,3,4,5) else frame)
palette=[(50,57,59),(122,127,119),(203,193,165),(75,116,117),(169,131,80),(67,73,72),(98,114,95),(167,75,50),
         (224,190,137),(179,168,141),(176,206,201),(62,75,83),(130,108,90),(196,146,66),(140,166,163),(221,152,121)]
for i,c in enumerate(palette):draw.rectangle((i*64,964,i*64+63,1023),fill=c)
for i,c in ((8,(255,207,136)),(10,(163,228,225)),(15,(255,147,98))):
    lights.rectangle((i*64,964,i*64+63,1023),fill=c)
# Sixteen membrane, metal and aggregate roofs. Give each island its own padded
# border. Roofs keep their color when the native renderer selects a distant mip.
roof_finishes = [
    (162,158,146), (163,151,132), (137,150,153), (162,166,153),
    (147,137,122), (146,155,153), (159,144,127), (132,149,145),
    (174,167,148), (147,151,157), (161,152,139), (146,156,146),
    (158,160,155), (160,152,143), (141,151,156), (169,158,141),
]
for i, base in enumerate(roof_finishes):
    tile = Image.new("RGB", (256,256), base)
    ink = ImageDraw.Draw(tile)
    weather = random.Random(941+i)
    def shade(delta):
        return tuple(max(0,min(255,c+delta)) for c in base)
    # Subtle patches of resurfacing, rolled-sheet seams and standing seams.
    for band in range(4):
        y = band*64
        ink.rectangle((0,y,255,y+63), fill=shade(weather.randint(-5,5)))
        start = weather.randint(-65,-7)
        for seam in range(start,256,weather.choice((83,96,112))):
            ink.line((seam,y,seam,y+63),fill=shade(-14),width=2)
        ink.line((0,y+1,255,y+1),fill=shade(-16),width=2)
        ink.line((0,y+3,255,y+3),fill=shade(8))
    if i%4==2:
        for x in range(13,250,21):
            ink.line((x,6,x,249),fill=shade(12),width=2)
    for _ in range(850):
        x=weather.randrange(256); y=weather.randrange(256)
        ink.point((x,y),fill=shade(weather.randint(-13,10)))
    atlas.paste(tile,(1024+(i%4)*256,(i//4)*256))
atlas.save(out/"NestFacade.png")
emission.save(out/"NestEmission.png")
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete()
verts,faces,coords=[],[],[]
lamp_faces = []
def face(vs,uv):
    offset=len(verts);verts.extend(vs);faces.append(tuple(range(offset,offset+len(vs))))
    coords.append([(u/atlas.width,1-v/atlas.height) for u,v in uv])
def panel(poly,z,h,style=0,solid=None,roof=None):
    a=[(x,y,z) for x,y in poly];b=[(x,y,z+h) for x,y in poly]
    def flat(color,n):
        # Give the game importer a real UV basis even on a single-color face.
        return [(color*64+32+18*math.cos(2*math.pi*i/n),992+18*math.sin(2*math.pi*i/n)) for i in range(n)]
    if roof is None:
        face(b,flat(1 if solid is None else solid,len(b)))
    else:
        xmin=min(x for x,y in poly); ymin=min(y for x,y in poly)
        width=max(x for x,y in poly)-xmin; depth=max(y for x,y in poly)-ymin
        u=1024+(roof%4)*256+12; v=(roof//4)*256+12
        face(b,[(u+230*(x-xmin)/max(.01,width),v+230*(y-ymin)/max(.01,depth)) for x,y in poly])
    face(a[::-1],flat(0,len(a)))
    for i,p in enumerate(poly):
        j=(i+1)%len(poly);w=math.dist(p,poly[j]);u=128*style+3
        uv=[(u,949),(u+min(121,w*15),949),(u+min(121,w*15),949-min(914,h*19)),(u,949-min(914,h*19))]
        face([a[i],a[j],b[j],b[i]],flat(solid,4) if solid is not None else uv)
# Neighbor centers on the Civ hex grid are (64,0) and (32,6*ROW).
HALF_WIDTH=32
RADIUS=2*HALF_WIDTH/math.sqrt(3)
ROW=RADIUS/4
NORMALS=[(math.cos(i*math.pi/3),math.sin(i*math.pi/3)) for i in range(6)]
def clip(poly, margin=0):
    for nx,ny in NORMALS:
        if not poly: return []
        result=[]
        prev=poly[-1]
        a=HALF_WIDTH-margin-nx*prev[0]-ny*prev[1]
        for cur in poly:
            b=HALF_WIDTH-margin-nx*cur[0]-ny*cur[1]
            if (a>0)!=(b>0):
                t=a/(a-b)
                result.append((prev[0]+t*(cur[0]-prev[0]),prev[1]+t*(cur[1]-prev[1])))
            if b>0: result.append(cur)
            prev,a=cur,b
        poly=result
    return poly

def quad(x,y,w,d):
    return [(x-w/2,y-d/2),(x+w/2,y-d/2),(x+w/2,y+d/2),(x-w/2,y+d/2)]

# Pavement stops at the outside of each sidewalk. Streets themselves run through
# the seam and have no enclosing coping or perimeter walls.
street_level=1.65
street_contour=[(RADIUS*math.cos(math.pi/6+i*math.pi/3),
                 RADIUS*math.sin(math.pi/6+i*math.pi/3)) for i in range(6)]
panel(street_contour,-2.1,2.23,solid=0)
def flat_quad(x,y,w,d,z,h,style,tone=None,roof=None):
    footprint=clip(quad(x,y,w,d),.025)
    if len(footprint)>=3: panel(footprint,z,h,style,solid=tone,roof=roof)

def wall_sign(x,y,z,w,h,front,tone):
    # Separate outward facing surfaces. At map zoom the strips read as occupied
    # floors and illuminated advertising panels, even after texture mipmapping.
    if front==1: corners=[(x-w/2,y,z),(x+w/2,y,z),(x+w/2,y,z+h),(x-w/2,y,z+h)]
    elif front==-1: corners=[(x+w/2,y,z),(x-w/2,y,z),(x-w/2,y,z+h),(x+w/2,y,z+h)]
    elif front==2: corners=[(x,y-w/2,z),(x,y+w/2,z),(x,y+w/2,z+h),(x,y-w/2,z+h)]
    else: corners=[(x,y+w/2,z),(x,y-w/2,z),(x,y-w/2,z+h),(x,y+w/2,z+h)]
    if any(nx*u+ny*v>HALF_WIDTH-.06 for u,v,_ in corners for nx,ny in NORMALS):return
    i=len(faces)
    uv=[(tone*64+7,1017),(tone*64+56,1017),(tone*64+56,970),(tone*64+7,970)]
    face(corners,uv)
    lamp_faces.append(i)
    lamp_tones.append(tone)

lamp_tones=[]
# A staggered period of five streets meets the neighboring hex at (64,0)
# and (32,6*ROW). Only the main street goes through; each side street serves
# a different set of lots, making T junctions and short back lanes.
bands=(0,.89,2.26,3.14,4.66,6)
lots=(
    (0,6.7,17,30.8,38.2,54,64),
    (0,11,18.8,28,44.5,52.7,64),
    (0,8.1,23.3,32.4,43.3,50,57,64),
    (0,14.2,24.5,30.3,41.1,57.8,64),
    (0,9.8,25,34.2,49.1,56,64),
)
shifts=(3.0,-1.1,4.2,-5.1,.6)

def windows(x,y,w,d,z,h,style,lot):
    # Light groups follow the occupants of one building. An unlit elevation,
    # a late office floor and scattered apartments read differently at night.
    tone=lot.choice((8,8,10,13))
    for side in (-1,1):
        for floor in range(1,int(h-.4),2):
            for axis in (0,1):
                if lot.random()>(.52 if style in (0,1,3,6) else .31):continue
                length=(w,d)[axis]
                bays=max(2,round(length/1.9))
                start=lot.randrange(bays)
                count=lot.randint(1,bays-start)
                center=((start+count*.5)/bays-.5)*length
                extent=length*(count-.22)/bays
                if axis:
                    wall_sign(x+side*(w/2+.031),y+center,z+floor,extent,.37,2*side,tone)
                else:
                    wall_sign(x+center,y+side*(d/2+.031),z+floor,extent,.38,-side,tone)

def building(x,y,w,d,z,h,style,roof,lot):
    flat_quad(x,y,w,d,z,h,style,roof=roof)
    windows(x,y,w,d,z,h,style,lot)

def service_roof(x,y,w,d,z,roof,lot):
    # Keep exposed roof around the stair/elevator headhouse. Equipment sits
    # against a side wall and leaves the main membrane readable from above.
    if min(w,d)<2.4 or lot.random()<.26:return
    sw=min(w*.31,2.1); sd=min(d*.43,2.6)
    sx=x+lot.choice((-1,1))*(w*.5-sw*.65-.18)
    sy=y+lot.uniform(-.18,.18)*d
    flat_quad(sx,sy,sw,sd,z,.68+lot.random()*.55,0,1,(roof+5)%16)
    if w>5 and lot.random()<.58:
        flat_quad(x-w*.19,y-d*.19,1.06,.70,z,.40,0,11,(roof+9)%16)

def tree(x,y,z,lot):
    flat_quad(x,y,.16,.16,z,.96,0,12)
    r=lot.uniform(.50,.74)
    # A shared, asymmetrical crown spans small individual trees on the pavement.
    outline=[(x+r*a,y+r*b) for a,b in ((.93,.20),(.42,.86),(-.44,.96),(-1,.26),(-.74,-.72),(.16,-.87),(.84,-.50))]
    peak=(x+.09,y-.06,z+2.0)
    for j,(ax,ay) in enumerate(outline):
        bx,by=outline[(j+1)%len(outline)]
        u=(6 if j in (0,2,5) else 3)*64+30
        face([(ax,ay,z+1.12),(bx,by,z+1.12),peak],[(u-6,985),(u+6,985),(u,997)])

def make_blocks(variant):
    for cycle in (-1,0):
        for band,edges in enumerate(lots):
            y0=(6*cycle+bands[band])*ROW
            y1=(6*cycle+bands[band+1])*ROW
            for period in (-1,0,1):
                origin=64*period+32*cycle+shifts[band]
                for lot_id,(left,right) in enumerate(zip(edges,edges[1:])):
                    x0=origin+left; x1=origin+right
                    lot=random.Random(4196+band*113+lot_id*23)
                    near=y0+(1.12 if band==0 else .52)
                    far=y1-(1.12 if band==4 else .54)
                    x=(x0+x1)/2; y=(near+far)/2
                    w=x1-x0-1.07; d=far-near
                    corners=quad(x,y,w,d)
                    if not clip(corners):continue
                    interior=all(nx*px+ny*py<HALF_WIDTH-.5 for px,py in corners for nx,ny in NORMALS)
                    if interior:
                        lot.seed(4196+band*113+lot_id*23+variant*3061)
                    style=lot.randrange(8); roof=lot.randrange(16)
                    flat_quad(x,y,w+.16,d+.12,.10,.26,0,1)
                    w-=lot.uniform(.19,.50); d-=lot.uniform(.26,.68)
                    base=.36; height=lot.uniform(2.8,5.7)
                    kind=lot.random()
                    if not interior and kind>.72:
                        kind=.32 if lot_id%2 else .64
                    if interior and variant==1 and lot_id%3==0:
                        kind=.15
                    if interior and variant==2 and (lot_id+band)%3==0:
                        kind=.86
                    # A paved forecourt gives selected busy blocks a pocket of trees
                    # and a recessed shopfront. The public street stays continuous.
                    if interior and d>7 and (lot_id+band+variant)%3==0:
                        flat_quad(x,y-d*.5+.72,w-.35,1.24,.36,.14,0,6)
                        for tx in (-.31,.29):
                            tree(x+tx*w,y-d*.5+.70,.50,lot)
                        d-=1.8; y+=.9
                    if kind<.21 and w>7:
                        # Party-wall shophouses: narrow frontages with independent
                        # heights and different roof finishes along the same block.
                        count=max(2,round(w/3.3))
                        for j in range(count):
                            bx=x+w*((j+.5)/count-.5); bw=w/count-.11
                            bh=height+lot.uniform(-.8,2.4)
                            bd=d*lot.uniform(.78,.99); by=y-(d-bd)*.5
                            building(bx,by,bw,bd,base,bh,(style+j)%8,(roof+j*3)%16,lot)
                            service_roof(bx,by,bw,bd,base+bh,(roof+j*3)%16,lot)
                        flat_quad(x,y-d*.5+.08,w*.91,.72,2.0,.13,0,(6,7,3)[lot_id%3])
                        continue
                    building(x,y,w,d,base,height,style,roof,lot)
                    z=base+height
                    # Setbacks leave terraces looked onto from neighbouring flats.
                    # A few long bars, offset corner towers, and L-shaped blocks
                    # share a street with much lower workshops and rowhouses.
                    if kind<.35:
                        service_roof(x,y,w,d,z,roof,lot)
                        continue
                    if kind<.57:
                        uw=w*lot.uniform(.72,.95); ud=d*lot.uniform(.37,.57)
                        h=lot.uniform(3.2,6.4)
                    elif kind<.81:
                        uw=w*lot.uniform(.45,.63); ud=d*lot.uniform(.67,.90)
                        h=lot.uniform(5.2,10.7)
                    else:
                        uw=w*lot.uniform(.56,.80); ud=d*lot.uniform(.55,.80)
                        h=lot.uniform(10.8,16.3)
                    sx=lot.choice((-1,1)); sy=lot.choice((-1,1))
                    ux=x+sx*(w-uw)*.43; uy=y+sy*(d-ud)*.42
                    facade=lot.choice((0,1,3,5,6,7))
                    building(ux,uy,uw,ud,z,h,facade,(roof+3)%16,lot)
                    if .35<=kind<.57 and w>7 and d>6:
                        wing_d=(d-ud)*.86
                        by=uy-sy*(ud+wing_d)/2
                        bw=uw*lot.uniform(.28,.42)
                        bx=ux+sx*(uw-bw)/2
                        building(bx,by,bw,wing_d,z,h*.74,style,roof,lot)
                    if kind>.91:
                        cw=uw*.72; cd=ud*.74
                        cx=ux+sx*(uw-cw)*.39; cy=uy-sy*(ud-cd)*.36
                        ch=lot.uniform(2.1,3.8)
                        building(cx,cy,cw,cd,z+h,ch,facade,(roof+1)%16,lot)
                        service_roof(cx,cy,cw,cd,z+h+ch,roof,lot)
                    else:
                        service_roof(ux,uy,uw,ud,z+h,(roof+3)%16,lot)
                    if lot.random()<.36:
                        wall_sign(x-w*.18,y-d/2-.045,1.85,min(3.3,w*.6),.48,1,lot.choice((8,10,15)))
def make_mesh(name, indices, mats, face_mats):
    positions=[]; polys=[]
    for i in indices:
        start=len(positions)
        positions.extend(verts[k] for k in faces[i])
        polys.append(tuple(range(start,len(positions))))
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(positions,[],polys)
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    uv=mesh.uv_layers.new(name="FacadeUV")
    for m in mats: mesh.materials.append(m)
    vertex_color=mesh.color_attributes.new(name="Color",type="BYTE_COLOR",domain="CORNER")
    for polygon,source in zip(mesh.polygons,indices):
        polygon.material_index=face_mats.get(source,0)
        for idx,point in zip(polygon.loop_indices,coords[source]):
            uv.data[idx].uv=point
            vertex_color.data[idx].color=(1,1,1,1)
    mesh.uv_layers.new(name="LightmapUV",do_init=True)
    mesh.uv_layers.active_index=0
    mesh.uv_layers.new(name="EmissiveUV",do_init=True)
    mesh.uv_layers.active_index=0
    return obj

def material(name, base, emission_color, strength):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    bs=m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value=(*base,1)
    bs.inputs["Roughness"].default_value=.78
    bs.inputs["Emission Color"].default_value=(*emission_color,1)
    bs.inputs["Emission Strength"].default_value=strength
    return m,bs

mat,bs=material("NestFacade",(.4,.4,.4),(0,0,0),.28)
for filename,slot in [("NestFacade.png","Base Color"),("NestEmission.png","Emission Color")]:
    t=mat.node_tree.nodes.new("ShaderNodeTexImage")
    t.image=bpy.data.images.load(str(out/filename))
    t.image.pack()
    mat.node_tree.links.new(t.outputs["Color"],bs.inputs[slot])
tones={8:("Amber",(1,.54,.18)),10:("Jade",(.25,.9,.81)),13:("Gold",(.93,.77,.28)),15:("Coral",(1,.33,.22))}
band_mats=[material("NestWindow"+name,rgb,rgb,1.25)[0] for name,rgb in tones.values()]
index_by_tone={tone:k for k,tone in enumerate(tones)}
ground_faces=len(faces); ground_verts=len(verts)
variants=[]
for variant,suffix in enumerate(("", "Market", "Terrace")):
    del verts[ground_verts:]; del faces[ground_faces:]; del coords[ground_faces:]
    lamp_faces.clear(); lamp_tones.clear()
    make_blocks(variant)
    for i,(x,y,z) in enumerate(verts):
        verts[i]=(x,y,z+street_level)
    lit=set(lamp_faces)
    parent=make_mesh("WingsNestSkyline"+suffix,[i for i in range(len(faces)) if i not in lit],[mat],{})
    child=make_mesh("WingsNestWindows"+suffix,lamp_faces,band_mats,{i:index_by_tone[t] for i,t in zip(lamp_faces,lamp_tones)})
    for target,base_name,scale in ((parent,"Nest",.1),(child,"NestWindows",.01)):
        bpy.ops.object.select_all(action="DESELECT")
        target.select_set(True)
        bpy.context.view_layer.objects.active=target
        bpy.ops.export_scene.fbx(filepath=str(out/(base_name+suffix+".fbx")),use_selection=True,global_scale=scale,axis_forward='Y',axis_up='Z',add_leaf_bones=False,bake_anim=False,use_triangles=True)
    variants.append((parent,child))
    if variant:
        for ob in (parent,child):
            ob.hide_render=True
            ob.hide_set(True)
    # Ground faces are shared templates; keep their authored elevation.
    for i in range(ground_verts):
        x,y,z=verts[i]
        verts[i]=(x,y,z-street_level)
obj,facade=variants[0]

# The presentation lights and ground are excluded from the game export.
scene=bpy.context.scene;scene.render.engine="CYCLES";scene.cycles.samples=24;scene.cycles.use_denoising=True
scene.render.resolution_x=1360;scene.render.resolution_y=1020;scene.render.resolution_percentage=100
scene.world.use_nodes=True;scene.world.node_tree.nodes["Background"].inputs[0].default_value=(.53,.62,.7,1);scene.world.node_tree.nodes["Background"].inputs[1].default_value=.48
def aim(ob,target): ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.light_add(type='AREA',location=(-32,-55,78));key=bpy.context.object;key.name="Daylight";key.data.energy=90000;key.data.shape="DISK";key.data.size=45;key.data.color=(1,.87,.69);aim(key,(0,0,0))
bpy.ops.object.light_add(type='SUN',location=(-32,-40,60));sun=bpy.context.object;sun.data.energy=2.1;sun.data.angle=.13;sun.data.color=(1,.94,.83);aim(sun,(0,0,0))
bpy.ops.mesh.primitive_plane_add(size=10000,location=(0,0,-.12));ground=bpy.context.object;ground.name="Studio ground";floor=bpy.data.materials.new("Warm grey ground");floor.diffuse_color=(.25,.27,.26,1);ground.data.materials.append(floor)
bpy.ops.object.camera_add(location=(59,-103,78));cam=bpy.context.object;aim(cam,(0,1,15));cam.data.type="ORTHO";cam.data.ortho_scale=91;cam.data.clip_end=1000;scene.camera=cam
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_matrix=cam.matrix_world.inverted()
        area.spaces.active.region_3d.view_perspective='CAMERA'
        area.spaces.active.shading.color_type='TEXTURE'
bpy.ops.object.select_all(action="DESELECT");obj.select_set(True);bpy.context.view_layer.objects.active=obj
scene.render.filepath="//Nest - map view.png"
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(out/"Nest District.blend"))
bpy.ops.render.render(write_still=True)
cam.location=(12,-104,49);aim(cam,(0,0,16));cam.data.ortho_scale=96
scene.render.filepath=str(out/"Nest - street view.png");bpy.ops.render.render(write_still=True)
cam.location=(59,-103,78);aim(cam,(0,1,15));cam.data.ortho_scale=91
scene.world.node_tree.nodes["Background"].inputs[0].default_value=(.17,.23,.39,1)
scene.world.node_tree.nodes["Background"].inputs[1].default_value=.22
sun.data.energy=.28;sun.data.color=(.48,.64,1)
key.data.energy=8500;key.data.color=(.55,.72,1)
bs.inputs["Emission Strength"].default_value=2.2
scene.render.filepath=str(out/"Nest - night view.png");bpy.ops.render.render(write_still=True)


# A contiguous three-hex preview uses exactly the three exported pairs.
sun.data.energy=2.1; sun.data.color=(1,.94,.83)
key.data.energy=90000; key.data.color=(1,.87,.69)
scene.world.node_tree.nodes["Background"].inputs[0].default_value=(.53,.62,.7,1)
scene.world.node_tree.nodes["Background"].inputs[1].default_value=.48
bs.inputs["Emission Strength"].default_value=.28
for pair,offset in zip(variants,((0,0),(64,0),(32,6*ROW))):
    for ob in pair:
        ob.hide_render=False
        ob.hide_set(False)
        ob.location.x,ob.location.y=offset
cam.location=(96,-111,105); aim(cam,(32,14,7)); cam.data.ortho_scale=150
scene.render.resolution_x=1450; scene.render.resolution_y=960
scene.render.filepath=str(out/"Nest - adjoining blocks.png")
bpy.ops.render.render(write_still=True)
