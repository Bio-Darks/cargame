# Arquitectura

## Estructura

```
scenes/
  main/Main.tscn             Escena raíz
  world/City.tscn            Ciudad procedural
  vehicles/Taxi.tscn         Taxi del jugador
  vehicles/TrafficCar.tscn   Tráfico
  actors/                    Passenger, DestinationMarker y estilo de peatones
  camera/                    ChaseCamera
  ui/HUD.tscn                HUD/menú/resumen
src/
  app/                       Orquestador, guardado
  gameplay/                  Economía, turno y carreras
  world/                     Ciudad, plano de distritos, vegetación,
                             mobiliario y peatones
  navigation/                Planificador A* y GPS para el minimapa
  vehicles/                  Controlador del taxi, visuales y tráfico
  actors/                    NPCs, estilo de peatones y destino
  ui/                        HUD, minimapa, controles táctiles y tema visual
  audio/                     Síntesis de motor/lluvia/UI
  gfx/                       Asset registry, materiales, vehículos y calidad
  gfx/shaders/               Shaders de asfalto, fachada, neón, cielo y HUD
  data/                      Perfiles de configuración (Resources)
assets/
  models/vehicles/taxi/      taxi.glb (modelo importado)
  models/actors/             pedestrian.glb (peatón con paraguas)
  models/props/              Assets CC0 de mobiliario y farolas
  textures/                  Sets PBR CC0 (albedo, normal, roughness, AO)
  textures/foliage/          Cartas de hojas con alfa para árboles/arbustos
  hdri/                      Cielo nocturno HDR
resources/config/            economy.tres (preset de economía)
tools/
  blender_build_taxi.py      Generador reproducible del taxi
  blender_build_pedestrian.py Generador del peatón
  source/taxi.blend          Fuente editable (ignorada por Godot)
  demo_driver.gd             Smoke test de carrera completa
  crash_probe.gd             Prueba de impacto/daño
  gps_probe.gd               Prueba de rutas sin giro en U
  inspect_glb.gd             Utilidad de inspección de assets
```

## Dónde tocar cada cosa

- **Conducción**: `src/vehicles/taxi_controller.gd` (física/input). El modelo
  separa velocidad longitudinal y corrección lateral de alta adherencia; los
  choques usan la normal de impacto para rebote, daño y penalización.
- **GPS y rutas**: `src/navigation/route_planner.gd` construye un A* sobre la
  rejilla de `city_layout.gd`. `gps_director.gd` recalcula la ruta, el giro
  siguiente y la entrega al minimapa. Si el taxi va en sentido contrario, el
  planificador evita el giro en U en la misma calle y dibuja la ruta completa
  rodeando la manzana.
- **Recogida/entrega**: `fare_service.gd` es una máquina de estados
  (espera → embarque → carrera → bajada). El pasajero camina a la puerta y
  sale a la acera; la tarifa solo corre mientras está a bordo.
- **Aspecto del taxi**: `src/vehicles/taxi_visuals.gd` y `assets/models/vehicles/taxi/taxi.glb`.
- **Tráfico**: `src/vehicles/traffic_manager.gd` y `traffic_car.gd`.
- **Ciudad**: `src/world/city_builder.gd` (orquesta), `city_layout.gd` (rejilla)
  y `city_plan.gd` (mapa de distritos, paletas, alturas y desgaste). El plano
  es determinista; `--random-city` cambia la semilla. El shader de asfalto
  recibe un mapa de desgaste por distrito para grietas, baches, parches y
  áridos blancos.
- **Vegetación / mobiliario**: `vegetation_builder.gd` y `street_furniture.gd`
  (MultiMesh para hojas y props CC0).
- **Peatones ambientales**: `src/world/pedestrian_ambience.gd`; el aspecto
  compartido con pasajeros vive en `src/actors/pedestrian_style.gd`.
- **Materiales y texturas**: `src/gfx/material_library.gd` + `assets/textures`.
- **Carreras/economía**: `src/gameplay/*` (separado del HUD y del mundo).
- **HUD**: `src/ui/hud.gd` (presentación, menús y controles táctiles; no
  contiene reglas de negocio). El minimapa está en `src/ui/minimap.gd`.
- **Calidad**: autoload `Quality` (`src/gfx/quality_manager.gd`).

## Mundo estructurado

- `city_plan.gd` define un mapa 6×6 de distritos (financiero, casco antiguo,
  industrial, residencial y parques). Cada distrito aporta paleta de fachadas,
  altura base, estilos de ventana, proporción de ventanas encendidas,
  escaparates, neones y nivel de desgaste.
- La semilla del plano es fija (`20261126`): la ciudad es un lugar coherente,
  no una tirada nueva cada partida. `--random-city` la varía.
- `_build_road_wear()` rasteriza un mapa RGBA de 256×256 sobre la ciudad:
  R = desgaste, G = suciedad, B = densidad de baches. El shader de asfalto lo
  muestrea por coordenada de mundo.
- El asfalto añade áridos blancos, grietas de alquitrán, parches, baches con
  borde roto, marcas desgastadas, aceite y un brillo húmedo mate.
- Los edificios usan `building.gdshader`: máscara de ventana por distancia
  firmada (SDF), cuatro familias de ventanas, detalles de alféizar y
  desvanecimiento de las ventanas lejanas para evitar aliasing.

## Convenciones de assets

Para sustituir el taxi por un modelo hecho por un artista:

1. Exporta un `.glb` con el frontal en **-Z** y escala en metros.
2. Nombra las ruedas `Wheel_FL`, `Wheel_FR`, `Wheel_RL`, `Wheel_RR` y sus
   pivotes de dirección `Wheel_FL_Pivot`, `Wheel_FR_Pivot`.
3. Nombra el material de pintura con `Paint`/`TaxiPaint` en el nombre, y los
   faros/ pilotos `Headlight`/`Taillight`; el sistema los detecta para pintar
   variantes de tráfico y encender luces de freno.
4. Coloca el origen en el suelo, bajo el centro del coche.
5. Guarda en `assets/models/vehicles/taxi/taxi.glb`; el juego lo carga solo.
   Si falta, usa el fallback procedural.

Para props: `src/gfx/asset_registry.gd` centraliza las rutas y
`AssetRegistry.instantiate()` se encarga del resto.

## Pipeline de assets

Los sets PBR se importan como texturas 3D de Godot: albedo en sRGB, normales
en modo Normal Map, roughness/AO lineales, mipmaps y compresión VRAM. Esto es
importante tanto para la iluminación como para el rendimiento (fue la
diferencia entre ~45 ms y ~7-13 ms por frame en la escena de prueba).

El HDRI se usa como cielo y fuente de reflexiones; el ambiente de la ciudad se
controla con un color propio para no depender del brillo del cielo.

## Pipeline de calidad

`Quality` detecta móvil/escritorio y ajusta MSAA (0 + FXAA en móvil, 2x en
escritorio), atlas de sombras, lluvia, lod de tráfico, número de luces y
reflection probe. El renderer del proyecto es **Mobile** para que el build
funcione en Android/iOS; para PC se puede cambiar a **Forward+** en
`project.godot` y activar SSAO/SSR/volumétricos en `Environment`.

## Nota honesta sobre AAA

Un look AAA no se consigue con geometría generada en código: requiere
modelos high-poly, escaneados o sculpts con retopología, texturas PBR de alta
resolución, looks de iluminación/bake y dirección de arte. Este proyecto deja
la pipeline preparada (GLB, PBR, HDRI, perfiles de calidad) y usa assets CC0 y
un modelo de taxi editable en Blender como base. Para el salto final hay que
sustituir el GLB del taxi, los edificios/props por packs de artista y hacer
bake de iluminación; el resto del juego no necesita cambios.
