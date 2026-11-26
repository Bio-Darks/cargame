# Créditos y licencias de assets

## Poly Haven (CC0)

Todos los assets de Poly Haven se distribuyen bajo **CC0 1.0 Universal**
(sin atribución obligatoria, pero se acredita igualmente).

- **Moonless Golf** — HDRI nocturno real con estrellas y horizonte iluminado.
  https://polyhaven.com/a/moonless_golf
  Archivo: `assets/hdri/moonless_golf_2k.hdr`
- **Asphalt 02** — set PBR (albedo, normal, roughness, AO).
  https://polyhaven.com/a/asphalt_02
  Archivos: `assets/textures/asphalt/*_2k.jpg`
- **Concrete Pavers 03** — set PBR para aceras.
  https://polyhaven.com/a/concrete_pavers_03
  Archivos: `assets/textures/pavers/*_2k.jpg`
- **Concrete Tile Facade** — set PBR para fachadas.
  https://polyhaven.com/a/concrete_tile_facade
  Archivos: `assets/textures/facade/*_2k.jpg`
- **Street Lamp 02** — farola modelada.
  https://polyhaven.com/a/street_lamp_02
  Archivo: `assets/models/props/street_lamp_02/`
- **Modular Street Seating** — bancos de calle.
  https://polyhaven.com/a/modular_street_seating
  Archivo: `assets/models/props/modular_street_seating/`
- **Metal Trash Can** — contenedor metálico.
  https://polyhaven.com/a/metal_trash_can
  Archivo: `assets/models/props/metal_trash_can/`
- **Fire Hydrant** — hidrante.
  https://polyhaven.com/a/fire_hydrant
  Archivo: `assets/models/props/fire_hydrant/`
- **Planter Box 03** — jardinera.
  https://polyhaven.com/a/planter_box_03
  Archivo: `assets/models/props/planter_box_03/`
- **Shrub 02** — arbusto y texturas de hojas.
  https://polyhaven.com/a/shrub_02
  Archivos: `assets/models/props/shrub_02/`, `assets/textures/foliage/`

Las cartas de hojas de árbol (`assets/textures/foliage/tree_leaves*.jpg/png`)
se componen a partir de fotografías de follaje CC0 de Poly Haven recortadas con
su canal alfa; se usan como geometría billboard para la vegetación lejana.

## Modelo del taxi

- `assets/models/vehicles/taxi/taxi.glb` generado para este proyecto con
  `tools/blender_build_taxi.py` (Blender 4.4).
- Fuente editable: `tools/source/taxi.blend` (excluida del import de Godot con
  un `.gdignore`). Se puede editar o sustituir libremente.

## Peatones

- `assets/models/actors/pedestrian.glb` generado para este proyecto con
  `tools/blender_build_pedestrian.py` (Blender 4.4): abrigo, bufanda y paraguas
  con materiales separados para variar colores por instancia.

## Motor

- Godot Engine 4.7 — MIT License. https://godotengine.org/license

Si se integran packs de terceros (Fab, Quixel, Sketchfab, etc.), añadir aquí
su licencia y conservar los archivos de licencia originales.
