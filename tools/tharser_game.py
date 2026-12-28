"""Turns Tharser_V4.py into a light, rigged game character (GLB) for Sunskip.
Usage: python tharser_game.py <Tharser_V4.py> <output.glb>   (needs the bpy module or Blender)
"""
import sys
import bpy
import numpy as np

source, output = sys.argv[-2], sys.argv[-1]
code = open(source, encoding='utf8').read().replace('STUDIO = True ', 'STUDIO = False')
code = code.replace('bpy.context.window.scene=scene', 'bpy.context.window.scene=scene if bpy.context.window else None')
space = {'__name__': 'tharser'}
exec(compile(code, source, 'exec'), space)
scene, root, head, torso = space['scene'], space['root'], space['head'], space['torso']

# Triangle budget per part, as a fraction of the sculpt.
def ratio(o):
    if o == head: return .036
    if o == torso: return .034
    n = o.name
    if n.startswith(('Contour', 'Meridian')): return .12
    if n.startswith(('Sun hoop', 'Crest', 'Belt rib', 'Inlay', 'Sash hem', 'Woven glyph', 'Eyelid', 'Pinna')): return .22
    if n.startswith(('Knuckle', 'Taloned', 'Branch node', 'Nostril', 'Pupil', 'Luminous', 'First point')): return .12
    return .22

graph = bpy.context.evaluated_depsgraph_get()
verts, tris, colors, glow = [], [], [], []
offset = 0
for o in [o for o in scene.objects if o.type == 'MESH' and o.parent == root]:
    for m in list(o.modifiers):
        if m.type == 'BEVEL': o.modifiers.remove(m)
    mod = o.modifiers.new('Game', 'DECIMATE'); mod.ratio = ratio(o)
bpy.context.view_layer.update()
graph = bpy.context.evaluated_depsgraph_get()
for o in [o for o in scene.objects if o.type == 'MESH' and o.parent == root]:
    me = bpy.data.meshes.new_from_object(o.evaluated_get(graph), depsgraph=graph)
    me.calc_loop_triangles()
    if not me.loop_triangles: continue
    v = np.empty(len(me.vertices) * 3, 'f'); me.vertices.foreach_get('co', v)
    t = np.empty(len(me.loop_triangles) * 3, 'i'); me.loop_triangles.foreach_get('vertices', t)
    mat = o.data.materials[0]
    p = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    rgb = np.array(p.inputs['Base Color'].default_value[:3])
    lit = p.inputs['Emission Strength'].default_value > 0
    # The sculpt is lit for a dark studio. Lift it towards the game's daylight palette.
    rgb = np.clip(rgb * 1.25 + .012, 0, 1) if not lit else np.clip(rgb * 1.0 + np.array([.02, .10, .12]), 0, 1)
    verts.append(v.reshape(-1, 3)); tris.append(t.reshape(-1, 3) + offset)
    colors.append(np.tile([*rgb, 1], (len(v) // 3, 1))); glow.append(np.full(len(t) // 3, int(lit)))
    offset += len(v) // 3
V, T, C, G = map(np.concatenate, (verts, tris, colors, glow))
print('GAME triangles', len(T), 'vertices', len(V), 'glow', int(G.sum()))

game = bpy.data.scenes.new('Game')
mesh = bpy.data.meshes.new('Tharser')
mesh.from_pydata(V.tolist(), [], T.tolist()); mesh.update()
layer = mesh.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
layer.data.foreach_set('color', C.astype('f').ravel())
mesh.color_attributes.active_color = layer
for name in ('Warden', 'Mark of the Upper'):
    m = bpy.data.materials.new(name); m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF']; p.inputs['Roughness'].default_value = .72
    mesh.materials.append(m)
mesh.polygons.foreach_set('material_index', G.astype('i'))
mesh.polygons.foreach_set('use_smooth', np.ones(len(T), dtype=bool))
mesh.set_sharp_from_angle(angle=.75)
body = bpy.data.objects.new('Tharser', mesh); game.collection.objects.link(body)

rig = bpy.data.armatures.new('Warden rig')
arm = bpy.data.objects.new('Rig', rig); game.collection.objects.link(arm)
if bpy.context.window: bpy.context.window.scene = game
with bpy.context.temp_override(scene=game, view_layer=game.view_layers[0], active_object=arm, object=arm, selected_objects=[arm]):
    game.view_layers[0].objects.active = arm
    bpy.ops.object.mode_set(mode='EDIT')
    bones = {'Root': (None, (0, 0, 0), .3), 'Chest': ('Root', (0, 0, 1.46), .3), 'Head': ('Chest', (0, -.02, 2.34), .25),
             'Arm.L': ('Chest', (-.46, 0, 2.06), -.3), 'Arm.R': ('Chest', (.46, 0, 2.06), -.3)}
    for name, (parent, at, size) in bones.items():
        b = rig.edit_bones.new(name); b.head = at; b.tail = (at[0], at[1], at[2] + abs(size))
        if parent: b.parent = rig.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
x, y, z = V.T
hd = step(2.28, 2.42, z) * (1 - step(.24, .30, abs(x)))
side = step(.36, .56, abs(x) + np.clip(z - 2.0, 0, 1) * -.35)
side = side * step(.95, 1.12, z) * (1 - hd)
chest = step(1.40, 1.72, z)
# Hands hang below the waist: they belong to the arm, never to the hips.
hand = (abs(x) > .60) & (z > .98); side = np.where(hand, 1, side); chest = np.where(hand, 1, chest)
weights = {'Head': hd, 'Arm.L': np.where(x < 0, side, 0), 'Arm.R': np.where(x > 0, side, 0)}
weights['Chest'] = np.clip(chest - hd - side, 0, 1)
weights['Root'] = np.clip(1 - sum(weights.values()), 0, 1)
for name, w in weights.items():
    g = body.vertex_groups.new(name=name)
    for level in np.unique(np.round(w[w > .004], 2)):
        g.add(np.nonzero(np.round(w, 2) == level)[0].tolist(), float(level), 'REPLACE')
mod = body.modifiers.new('Rig', 'ARMATURE'); mod.object = arm; body.parent = arm
with bpy.context.temp_override(scene=game, view_layer=game.view_layers[0]):
    bpy.ops.export_scene.gltf(filepath=output, export_format='GLB', use_active_scene=True, export_animations=False,
        export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_texcoords=False, export_yup=True)
