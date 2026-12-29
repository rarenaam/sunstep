# Arcana 2.0 for Godot 4.8

The library targets the GL Compatibility renderer. Its coordinates use metres, +Y up, the ground at y = 0 and local +X as the usual travel direction. Put the **Arcana** directory directly under the destination project's root. Absolute resource paths assume **res://Arcana/**. No catalog, autoload, external add-on, network connection or gameplay script is required.

## Use a clip package

1. Extract the ZIP to an empty staging directory. In a clean project, copy its Arcana folder and wait for Godot's file import.
2. Drag the scene from **Arcana/Clips/** into a 3D level with a camera. Run that level to see the animation. The scene exposes fidelity and repeat. The clip JSON next to it contains the exact layer transforms and parameter values.
3. When the target already has the full library at the same revision, copy only the new Clips directory. Each standalone ZIP contains a reduced manifest. Copying that manifest over the full library would remove other entries from the registry. For several partial packages install the full library first, then merge their Clips directories.
4. For game exports use all resources and include ***.json** in the non-resource export filter. The catalog's ZIP writer runs from editable project source because it reads the shader, script, PNG and documentation bytes.
5. The optional Bakes folder contains a 4 by 4, row-major RGB flipbook with black backing. Use additive blending. A static GLB appears only for clips with solid geometry. It captures the solid components active at a sample time, with simplified materials. It cannot reproduce procedural shaders, ribbons, animated deformations, spatial occlusion or particles. Use the native clip to preserve the effect.

## Trigger an individual effect

```gdscript
const Effect = preload("res://Arcana/Effect.tscn")

func cast(id: String, at: Vector3):
    var visual = Effect.instantiate()
    add_child(visual)
    visual.global_position = at
    visual.auto_free = true
    visual.configure(id, {"loop": false, "scale": 0.9}, 2)
```

Pass an ID installed in the current manifest. For example, the full library includes `rifts.rift` and `rituals.summon`. Native effects are cosmetic. Projectiles use a local demonstration trajectory and do not implement gameplay movement, damage, collision, network state or Astral Form. For an externally driven projectile, set the instance's `data` to a deep copy first and change the copy's motion to `"still"`. Parent the visual to the gameplay object and account for the component height.

## Use a composition without a scene

```gdscript
const Registry = preload("res://Arcana/Registry.gd")
const Sequence = preload("res://Arcana/Sequence.gd")

func play_clip(path: String):
    var recipe = Registry.read(path)
    var s = Sequence.new()
    add_child(s)
    if not s.build(recipe.layers, 2):
        s.queue_free()
        return
    s.loop = false
    s.completed.connect(s.queue_free)
```

For scrubbing set `running = false` on Sequence, or `autoplay = false` before adding an Effect. Call `seek(seconds)` with local playback time. Duration / speed is the rendered length. A sequence ends at the largest delay plus rendered length. Sequence.loop repeats the entire arrangement. To cycle one layer until the composition ends, set its optional `repeat` field. Existing layers without this field play once. A persistent asset with `params.loop` enabled uses a sustained cyclic envelope. To give that layer a one-shot attack and release, set its `params.loop` to false before building. Standalone players still wrap on `params.loop`. Reuse an Effect by seeking back to zero and setting playing to true. Use configure again when changing ID, count, quality or seed.

## Author a sequence in code

The version 2 manifest preserves all earlier IDs, defaults, transforms and public player methods. Layer dictionaries can include `visible`, `repeat`, `linked`, `group`, `group_muted` and `tracks`. Playback uses the stored colors. Group actions and palette linking are editing operations. Hidden layers retain their duration. Keys use ascending normalized time, a value within the channel bounds and the interpolation leading to the next key.

```gdscript
var halo = Registry.layer("rifts.rift")
halo.tracks = {"emission": [[0.0, 0.3, "Smooth"], [0.5, 1.3, "Ease out"], [1.0, 0.3, "Linear"]]}
var wisp = Registry.layer("environment.wisps", {"duration": 2.6})
wisp.repeat = true
wisp.pos = [0.0, 0.0, -0.5]
var sequence = Sequence.new()
add_child(sequence)
if sequence.build([halo, wisp], 2):
    sequence.loop = true
```

Use `Registry.CHANNELS`, `Registry.CURVES` and `Registry.channel_range(key)` for the supported bounds. The shipped code validates up to 32 layers and 128 keys per channel. When changing a standalone effect in place, edit its params and call `apply_values()` then `seek()`. Reconfigure when a field affects mesh or swarm allocation.

## Rendering and tuning

- Quality 0 through 3 selects Low, Medium, High and Ultra. The count multiplier per stream is 0.27, 0.55, 1 or 1.62. Set the fourth configure argument to 0.1–1 for additional density reduction at spawn. Budgets below 0.63 cap geometry at Medium and below 0.31 at Low. Alternatively use `visual.configure_for_distance("rifts.rift", {}, 3, metres)` to select the budget at spawn. Reconfigure on a distance boundary and seek to the desired time if the effect needs a different budget during playback.
- A FIFO holds up to 384 recently inserted procedural mesh and swarm entries. The player shares cached meshes, seeded MultiMeshes, texture maps and shader programs. Each stream has one GPU-driven MultiMesh. Timed vertex positions are analytic, so scrubbing is deterministic. Shader materials remain per component for independent clocks. Limit overlay area and overlapping transparent surfaces on screen.
- Glow is authored locally in the shader. Ground light is a projected-looking horizontal glow quad. Curved, displaced shells form fog, flames and plasma. The ten rifts include specialized surfaces or traveller geometry. At Ultra and a density of at least 0.75 each rift can add one unshadowed local light. Limit simultaneous lights to the receiving scene’s budget. Reflections, sky, weather and stage geometry live exclusively in Catalog. There is no requirement for engine-wide bloom, volumetric fog or postprocessing. Keep the floor on the local XZ plane and orient the effect to slopes. Position cards just above the receiving surface.
- Main color, rim and highlight are stored as sRGB HTML hex values. Angles in layer data and heading use degrees. Speed and particle velocity are independent. Distortion bends local geometry and texture coordinates. It does not sample the host camera color buffer.
- Static defaults live in Assets. Use a deep copy of a layer before editing or saving. The registry loads each file referenced by manifest.json. New recipes must use supported component names and the documented parameter schema. Cost labels are qualitative authoring estimates. Keep both procedural maps mipmapped when importing a standalone package. For edits to the project’s shader set, maintain the manifest dependency list and per-recipe dependencies together.
- Forward+, mobile devices, packed game exports and the live game have not been validated here. Check draw order, tone mapping, visibility range, frame pacing and custom import settings in the receiving project.
