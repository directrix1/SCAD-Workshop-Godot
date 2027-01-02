# SCAD Workshop for Godot 4.8

Build editable OpenSCAD models, import them as articulated Godot scenes, and animate their named parts from game code. The addon uses GDScript and the system OpenSCAD executable. There is no external converter or Blender step.

## Run the included example

1. Extract the archive into an empty directory and open its project.godot in Godot 4.8. Wait for the initial import. The sample project enables SCAD Workshop.
2. Press F5. The rover rotates its turret, elevates the cannon, and spins its wheels. Drag to orbit, scroll to zoom, and press Space to toggle autoplay. Arrow keys aim and W/S turn the wheels. Press F8 to return to the editor.
3. Double-click demo/Rover.scad in FileSystem to open it in the OpenSCAD workspace. Change a dimension, then save. The 3D preview shows unsaved changes. The game uses the last imported scene.
4. Open demo/HeadBotDemo.tscn and press F6. HeadBot wanders, chatters its jaw and follows the cursor with its eyes. Space pauses wandering and T toggles talking. Its materials live in demo/materials beside the model. The script drives any model whose Jaw, EyeLeft and EyeRight parts face the model front, so you can swap in your own head.

## Add to your own project

Copy only the complete **addons/scad** directory into your project under **res://addons/scad**. Keep the hidden lib/.gdignore file so Godot skips the helper itself. Enable **SCAD Workshop** under Project Settings → Plugins. Reopen the project if existing SCAD files are missing from FileSystem. Drag a .scad asset into a scene or instantiate it as a PackedScene. Keep game scripts outside generated scenes so reimport cannot replace them. Put materials in res://materials or in a materials folder beside your models. The example materials in demo/materials are a starting point.

The editor must be able to run `openscad` through PATH. If needed, set `scad/executable` under Project Settings with Advanced Settings enabled to the full binary path, then reimport. For a sandboxed editor the binary must be accessible from inside that sandbox. The exported game only needs Godot resources and the included runtime scripts. Only open trusted projects and SCAD sources. The importer invokes a local process and SCAD can read local files.

## Editor controls

- Double-click a .scad file in FileSystem, or select it and press Enter, to open it in the workspace. Right-click offers **Edit in OpenSCAD workspace** too, while the context menu's Open keeps Godot's imported-scene choices.
- **New** in the workspace starts from a starter model, an empty .scad file, or a base material. FileSystem's **Create New** menu offers **OpenSCAD Model...** and **SCAD Material...** in the clicked folder. A new material is a ShaderMaterial for the bundled triplanar shader with every default parameter written out, opened in the Inspector.
- Live rebuilds 700 ms after the last edit. Turn it off for heavy models and use Build or Ctrl+Enter. Drag to orbit, middle-drag to pan, wheel to zoom, double-click or Frame to refit.
- The axis widget in the preview's corner is labelled in SCAD axes, with Z up. Click an axis to look from that side, for example Z for the top view, and click it again for the opposite side. Dragging across the widget orbits as usual.
- Syntax colours follow the text editor theme in Editor Settings.
- Ctrl+S saves and requests a filesystem scan. Save as creates another asset. One document is open at a time. A changed file on disk is protected against an ordinary save.
- Ctrl+Space requests completion. The editor suggests built-ins, local declarations, helper arguments, body and collision options, and .tres names from the model's material folders. F12 or Definition jumps to a declaration in the current file. Put a declaration at the start of a line for indexing. Signature hints use simple call matching.
- Compiler errors appear below the editor. A reported source line is highlighted. A failed build keeps the last valid preview.
- Optionally set `scad/language_server` to a local Leathong openscad-lsp executable, then reopen the editor. The plugin starts it with --stdio for additional completion labels on saved documents. Built-in features work independently. This is a small completion client, without full LSP navigation, snippet expansion or refactoring.

## Model format

The importer includes addons/scad/lib/godot.scad automatically. To open a model in standalone OpenSCAD, add an explicit relative include such as `include <../addons/scad/lib/godot.scad>` in the demo directory. Standalone preview shows the geometry and part transforms. Godot provides the materials, markers, joints and physics.

```scad
part("Machine", body="rigid", mass=45) {
    part("Base", collision="box")
        material("enamel") cube([2,3,1], center=true);

    part("Arm", position=[0,0,0.5], collision="convex") {
        material("steel", scale=[2,1,1], rotation=[0,0,90])
            translate([-0.1,0,0]) cube([0.2,2,0.2]);
        marker("Tip",[0,2,0.1]);
    }
}
```

```gdscript
var model := preload("res://Machine.scad").instantiate()
add_child(model)
model.get_node("Arm").rotate_x(0.3)
var tip: Transform3D = model.get_node("Arm/Tip").global_transform
```

The default is one metre per SCAD unit. Select the asset in the Import dock, set **Metres Per Unit** to 0.001 for millimetres, and reimport. SCAD coordinates [x,y,z] map to Godot [x,z,-y]. Angles are degrees in SCAD, applied X then Y then Z. The importer reverses triangle winding for Godot.

### Hierarchy

`part(name, position=[0,0,0], rotation=[0,0,0], body="none", collision="none", mass=1, pivot=[0,0,0])`

- A single top-level part becomes the root. Several top-level parts get a common file-named Node3D. Use stable, unique sibling names, preferably letters, digits and underscores. Reserve / @ # for internal use. Use str() to produce distinct names in loops.
- Position and rotation are relative to the parent. Model a wheel around its axle at local zero, then place it using position. For off-centre geometry, pivot is a point in the part's unrotated coordinates. The transform is position + pivot + R(point − pivot). The importer recentres meshes, child nodes and collisions accordingly.
- Use part arguments for placement of nodes. Ordinary translate/rotate/scale go **inside** a part, around geometry. A transform surrounding part() cannot be recovered as a node transform. Use explicit transforms on marker() and joint() too.
- An untagged part gets a default visual mesh if it has direct geometry. A plain 3D SCAD file also imports as a single mesh, and an empty file as an empty Node3D. Once you use material() on a part, label all of its visible solids. Define complete difference(), hull() or other operations inside each material group. Boolean operations across parts or separate material groups are unsupported. Do not use OpenSCAD's ! modifier in imported models, since the importer uses it to select each part.
- Body options are none, rigid, static, character, animatable, area, vehicle and wheel. Mass in kg applies to rigid bodies and vehicles. Put a wheel body directly under a vehicle. For decorative or manually driven wheels use ordinary parts. Wheel suspension, motor control, joint limits and other gameplay settings belong in Godot.

### Materials

`material(name, scale=[1,1,1], rotation=[0,0,0], offset=[0,0,0], id="", smooth=true)`

Shading is automatic by default. Neighbouring faces that meet at less than the crease angle, 40 degrees, share angle-weighted vertex normals. Curved surfaces with $fn of 10 or more look round, while box edges, 45-degree chamfers and cylinder rims stay sharp. Set `smooth=false` for flat facets, a number for a custom crease angle in degrees, or 180 to blend every edge. Change the default angle per asset with **Smooth Angle** in the Import dock. 0 there makes omitted and `smooth=true` groups flat.

For material("NAME") the importer loads the first NAME.tres it finds in the materials folder beside the .scad file, then in res://materials. Keep model-specific materials next to the model and shared ones in res://materials. The addon ships the triplanar shader but no materials. The example steel, rubber, enamel, copper, porcelain and iris materials live in demo/materials. Copy any you want to reuse into res://materials. A missing resource, or the name "default", gets a white fallback. To make a material, choose **New → Material...** in the workspace, or duplicate demo/materials/steel.tres into one of those folders and rename it, then edit its shader parameters. Save the resource. Reimport if adding a previously missing material or one that should override another folder.

The included opaque shader projects in local SCAD axes without UVs. Scale is repetitions per metre, rotation orients the texture frame in degrees, and offset is measured in repeats. Texture coordinates use inverse rotation, then scale and offset. Tint, albedo, packed occlusion/roughness/metallic, normal texture, normal strength and blend sharpness are configurable. Raise normal strength from zero for normal maps. Roughness and metallic multiply the packed channels. The example steel uses a small procedural striped texture.

Instances share a ShaderMaterial and supply texture_scale, texture_rotation and texture_offset as vec3 instance uniforms. Custom shaders need compatible declarations. StandardMaterial3D gets a private triplanar copy with scale and offset only. For arbitrary rotation use the supplied shader. Same-name groups on one part merge by default. Use distinct id strings for different mappings on the same part.

### Physics and sockets

Use collision="box", "sphere", "capsule", "cylinder", "convex", "decompose" or "trimesh" to fit shapes to the part's own visible meshes. Child parts are excluded. The default is "none". Primitives approximate bounds, cylinders and capsules default to SCAD Z, convex gives one hull, and decompose uses Godot convex decomposition. Reserve trimesh for stationary static bodies.

```scad
part("Engine", body="rigid", collision="custom") {
    material("steel") cylinder(h=2,r=1);
    collision("box") translate([0,0,0.5]) cube([2,2,1],center=true);
    collision("cylinder", id="shaft", axis="x")
        translate([0,0,1.4]) rotate([0,90,0]) cylinder(h=3,r=0.4,center=true);
    marker("Socket", [1.5,0,1.4], [0,0,90]);
}
```

`collision(shape="convex", id="", axis="z")` is invisible. Provide distinct ids for multiple shapes of the same kind. Axis accepts x, y, z. Shapes become direct children of the nearest physics body or area. Without one, the addon creates a static body under the part. A runtime script updates the relative transforms of shapes attached to an ancestor body on physics ticks. Animate those parts in _physics_process. This does not simulate independent forces or suspension. For real mechanical constraints use separate bodies and joints.

`marker(name, position, rotation)` creates a Marker3D. Both vectors default to zero. Its forward direction is local SCAD +Y, Godot −Z.

```scad
part("Gate") {
    part("Post",body="static",collision="box")
        translate([-0.1,0,1]) cube([0.2,0.2,2],center=true);
    part("Door",body="rigid",collision="box")
        translate([1,0,1]) cube([2,0.1,2],center=true);
    joint("Hinge","hinge","/Gate/Post","/Gate/Door",[0,0,1],[90,0,0]);
}
```

`joint(name,type,a,b,position=[0,0,0],rotation=[0,0,0],exclude=true)` accepts hinge, pin, slider, cone_twist and 6dof. Reference physics bodies by absolute SCAD part paths. An empty b anchors to the world. The final flag excludes collision between connected bodies. The preview freezes physics and disables joints.

## Performance and limits

A metadata pass discovers evaluated part paths, including loops. Separate binary STL passes isolate each mesh group, custom collision group, and untagged part. The importer creates indexed ArrayMeshes with flat or crease-angle smooth shading. These files have no UV unwrap, tangents, skinning or automatic LOD. Use modest $fn values. Build time scales with the number and complexity of groups. Live preview runs OpenSCAD in a worker. Cancellation takes effect between invocations. Godot's normal import on save and convex decomposition can still pause the editor.

The importer resolves local literal include/use paths and common literal import/surface paths. Computed relative paths may need absolute paths. Put SCAD-only libraries in a .gdignore directory to avoid importing them as models. Reimport dependants manually after editing a shared include. Metadata passes use OpenSCAD echo precision, so avoid extreme coordinate ranges. Keep model generation deterministic across passes.

## Checks

From the extracted example project run

```sh
godot --headless --editor --import
godot --headless -s tests/smoke.gd
godot --headless --quit-after 10
```

Targeted Godot 4.8 stable on Linux with OpenSCAD 2021.01. The demo tests check imported hierarchy, collider following, material sharing, pivot offsets, a joint, material lookup, the animated HeadBot demo, shading, empty files and generated collision shapes. The addon's UI only loads with a graphical display.

## License

SCAD Workshop is licensed under the Mozilla Public License 2.0. See LICENSE. Every source file carries the MPL notice. Bundled data files without a header, such as the .tres materials, the demo scene and plugin.cfg, are MPL-2.0 as well, as Exhibit A of the license permits.

Your games are not affected. Scripts, scenes, models, materials and exported builds you make with the addon may be proprietary or licensed however you like, with no obligation to open them. Shipping the addon's runtime scripts inside a Godot export only keeps those addon files under MPL, which the published source already satisfies.

Modifying the addon itself is where the copyleft applies: distribute changed addon files and those files must stay MPL-2.0 and remain available in source form. Contributions back are welcome and encouraged, see CONTRIBUTING.md.
