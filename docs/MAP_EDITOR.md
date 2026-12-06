# Map editing

Open the client project in Godot 4.7.2. Enable **Disaster Map Editor** under
Project Settings > Plugins if the map toolbar is missing. Reopen the project
after installing the plugin. Open a `scenes/map_*.tscn` scene in the 2D workspace.

The plugin shows static sprite frames without starting gameplay. It never runs
map controllers in the editor. Game animation, palette filters and procedural
effects still need a running game to preview accurately.

- **Map helpers** toggles translucent sprites for invisible geometry and markers.
- Scene-based maps: select nodes in the Scene tree, move them with the standard
  2D tools, edit sprite/frame/depth/image scale in Inspector, and save with Ctrl+S.
- JSON-based maps: select an object in the **Map Objects** dock. Move it in the
  2D workspace or edit its Position and exported fields in Inspector. Use
  **Duplicate object** to add another object with the same mechanics and groups.
  Use **Save map JSON** to write changes; Ctrl+S also saves the external data.
  A `.json.bak` backup is written before saving. Save before switching scenes.
  These preview objects are temporary and do not become duplicate gameplay nodes.
- Tile strips in JSON maps are visual references. Edit the manifest's `tiles`
  entries to change strip sprite, depth or vertical offset; they are not saved
  from preview objects. Background scrolling and other source properties remain
  in the manifest and are preserved when saving object changes.
- Use `image_xscale`, `image_yscale` and `sprite_rotation` for object transforms;
  the port's collision code reads these fields rather than Node2D Scale/Rotation.

**Copy map...** saves a separate scene and, when applicable, a separate JSON
manifest. This is a local template with the original map's ID and mechanics.
It can be opened and edited immediately; it is not automatically a new online
map. For a new online map, assign a unique catalog ID, provide client and server
rules/HUD/world data, and update the server's voting/profile/map ID limits.
Do not publish two different maps under the same ID.

The server simulates its own geometry. After changing an existing map, close
running test instances and export its collision data from PowerShell (replace
`8` with the map's catalog ID):

```powershell
Set-Location C:\Users\dimki\Desktop\Disaster2D-Godot
& .\Godot\Godot_console.exe --headless --path . --script res://tools/export_map_geometry.gd -- C:/Users/dimki/Desktop/DisasterServer-Godot 8
```

Then rebuild both client and server for multiplayer testing. A client-only map
edit does not change the authoritative server's collision geometry.
