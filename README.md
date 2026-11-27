# Taxi Nocturno

Juego móvil de taxis en 3D para **Godot 4.7** (renderer Mobile), con una
ciudad nocturna procedural y una pipeline preparada para assets reales: GLB,
materiales PBR y HDRI. Todo el gameplay (recogida, destino, cobro, propinas,
tráfico y turno) está implementado y separado por dominios.

![Gameplay](docs/gameplay.png)

## Cómo ejecutarlo

1. Abre `project.godot` con Godot 4.7.
2. Pulsa **F5**. Escena principal: `scenes/main/Main.tscn`.
3. Pulsa **COMENZAR TURNO**.

En móvil: desliza el volante y mantén los pedales.

| Acción | Móvil | Teclado |
| --- | --- | --- |
| Girar | Volante (abajo izquierda) | `A` / `D` o flechas |
| Acelerar | **GAS** (abajo derecha) | `W` / flecha arriba |
| Frenar / atrás | **FRENO** | `S` / flecha abajo |
| Recoger pasajero | Detenerse junto a la baliza ámbar | — |
| Terminar carrera | Detenerse en la baliza cian | — |

## La ciudad y la calle

El mundo ya no es una rejilla uniforme generada al azar: hay un **plano de
distritos estructurado** (`src/world/city_plan.gd`) que se repite en cada
partida (usa `--random-city` si quieres variar la semilla).

- **Distrito financiero**: torres altas, ventanas de oficina y calles limpias.
- **Casco antiguo**: ladrillo, edificios bajos, ventanas pequeñas, calzada
  gastada y bolsas de basura en las aceras.
- **Polígono industrial**: naves bajas, asfalto parcheado, baches y suciedad.
- **Barrios residenciales** y tres parques con césped, árboles y mobiliario.
- El **asfalto** tiene áridos blancos, grietas de alquitrán, parches, baches,
  marcas desgastadas y un mapa de desgaste por distrito.
- Las **ventanas** usan una máscara SDF con antialiasing, cuatro estilos por
  edificio y desvanecimiento a distancia: sin parpadeo ni bandas negras.
- Los edificios deteriorados tienen bolsas de basura, toldos y escaparates
  distintos según el barrio.

![Menú](docs/menu.png)

![Resumen del turno](docs/results.png)

## Bucle de juego

- Hasta 3 pasajeros esperan en las aceras. La brújula, el minimapa y la ruta
  GPS apuntan al más cercano.
- Hay que **detenerse junto al pasajero**: camina hasta la puerta, sube y
  entonces empieza la tarifa.
- La ruta GPS se muestra en el **minimapa** y el HUD indica el próximo giro
  (“GIRA A LA DERECHA EN 40 m”). Si circulas en sentido contrario, el GPS
  recalcula la ruta completa rodeando la manzana en lugar de ordenarte un giro
  en la misma calle. El destino aparece con nombre real.
- Al llegar, hay que detenerse: el pasajero baja, camina a la acera y se cobra
  la carrera.
- La tarifa es `base + distancia + propina por rapidez − golpes`. Los golpes
  fuertes dañan el taxi y reducen su velocidad punta.
- El turno dura 4 minutos; al terminar se muestra el resumen y se guarda el
  récord en `user://taxi_nocturno.cfg`.

## Conducción

El controlador (`src/vehicles/taxi_controller.gd`) usa un modelo longitudinal
con curva de motor, frenada, resistencia y corrección lateral de alta adherencia:
- **Arranque y frenada progresivos**, con marchas simuladas para el sonido.
- **Agarre estable**: el coche no derrapa de forma artificial; la dirección
  responde con la velocidad y recupera la trazada sola.
- **Choques con normal de impacto**: rebote, pérdida de velocidad, daño,
  chispas, sacudida de cámara y penalización solo en golpes fuertes.

## Arquitectura

```
src/
  app/            main.gd (orquestador), save_service.gd
  gameplay/       economy.gd, shift_manager.gd, fare_service.gd
  world/          city_builder.gd, city_layout.gd, city_plan.gd,
                  vegetation_builder.gd, street_furniture.gd,
                  pedestrian_ambience.gd
  navigation/     route_planner.gd (A* sobre la rejilla), gps_director.gd
                  (ruta, giros y minimapa)
  vehicles/       taxi_controller.gd, taxi_visuals.gd, traffic_manager.gd, traffic_car.gd
  actors/         passenger.gd, pedestrian_style.gd, destination_marker.gd
  ui/             hud.gd (HUD, menú, resumen y controles táctiles), minimap.gd
  audio/          audio_director.gd (motor, lluvia y SFX sintetizados)
  gfx/            asset_registry, material_library, vehicle_asset, quality_manager
  gfx/shaders/    asfalto, edificios, neón, cielo, viñeta, HUD
  data/           economy_profile.gd (Resource)
scenes/           main, world, vehicles, actors, camera, ui
assets/
  models/vehicles/taxi/   taxi.glb (13k tris, modelo 3D)
  textures/               PBR CC0 1K (albedo, normal, roughness, AO)
  hdri/                   cielo nocturno HDR
resources/config/         economy.tres
tools/                    generador Blender, smoke test y utilidades
```

Documentación detallada: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).
Créditos y licencias: [`THIRD_PARTY.md`](THIRD_PARTY.md).

## Pipeline gráfica

![Taxi modelado](docs/taxi_preview.png)

- **Taxi modelado en Blender** (`tools/blender_build_taxi.py`) y exportado como
  `assets/models/vehicles/taxi/taxi.glb`. Sustituye las cajas anteriores; el
  tráfico reutiliza el mismo GLB con repintado y sin cartel. La fuente editable
  está en `tools/source/taxi.blend`.
- **Materiales PBR CC0** de Poly Haven para asfalto, aceras y fachadas,
  importados con mipmaps y compresión VRAM.
- **HDRI nocturno real** para cielo y reflexiones; el ambiente de la ciudad se
  controla con un color propio.
- **Reflection probe** de ciudad, lluvia, niebla, glow, viñeta y gradiente de
  HUD; el asfalto usa huellas de neumático, grano fino y humedad mate (sin
  parches negros especulares).
- **Detalle arquitectónico**: bandas de forjado, cornisas, equipos de azotea,
  toldos, escaparates luminosos y neones orientados a la calle.
- **Vegetación y mobiliario**: árboles/arbustos con cartas de hojas escaneadas
  y troncos modelados, bancos, jardineras, contenedores, hidrantes y farolas
  Poly Haven CC0 repartidos por parques y aceras.
- **Peatones con paraguas** (`assets/models/actors/pedestrian.glb`) paseando
  por las aceras y esperando como pasajeros, con colores de abrigo/paraguas
  distintos por instancia.
- **Minimapa y destinos con nombre** (Estación Central, Aeropuerto, Plaza
  Mayor...) para orientarse en la ciudad de 6×6 manzanas.
- **Quality autoload** para ajustar MSAA/FXAA, sombras, lluvia, luces, tráfico
  y reflection probe entre móvil y escritorio.

Para sustituir el coche por un asset AAA: exporta un GLB con el frontal en
`-Z`, las ruedas `Wheel_FL/FR/RL/RR`, los pivotes `Wheel_*_Pivot` y materiales
con `Paint`, `Headlight` y `Taillight` en el nombre. El resto no cambia. Los
detalles están en `docs/ARCHITECTURE.md`.

## Realismo AAA: qué falta y qué ya está resuelto

Las cajas procedurales nunca serán AAA. Ahora el vehículo héroe es un modelo
3D editable, las superficies usan PBR/HDRI y existe un pipeline para importar
modelos reales. Para el salto final hacen falta assets de artista (vehículos
high-poly, edificios/props, personajes), texturas de alta resolución y bake de
iluminación. El proyecto ya está preparado para recibirlos sin tocar el
gameplay: basta con reemplazar los GLB y los sets PBR. Esa es la parte que no
se puede resolver solo con código.

## Rendimiento

Con el perfil de escritorio (1280×720, MSAA 2x, reflection probe, 1K PBR) la
escena medida con Movie Maker rinde **~11 ms/frame en el menú y ~16.5
ms/frame** en la secuencia completa sobre una RTX 3050, incluyendo la captura,
la ciudad estructurada y el GPS en tiempo real. En móvil `Quality`
desactiva MSAA (FXAA), el reflection probe, reduce luces, lluvia, tráfico,
árboles y número de peatones; las texturas están comprimidas en VRAM y con
mipmaps. Aun así, un móvil de gama baja necesitará bajar más la calidad o los
assets.

Ajusta todo en `src/gfx/quality_manager.gd`. Si añades modelos AAA, revisa el
presupuesto de triángulos/draw calls y usa LOD; la pipeline no lo limita.

## Desarrollo y pruebas

- `-- --autostart`: salta el menú (cómodo para capturas).
- `-- --autostart --demo`: smoke test automático que conduce, recoge un
  pasajero, completa el destino, cobra y muestra el resumen.
- `-- --autostart --crashprobe`: lanza el taxi contra una fachada y comprueba
  impacto, daño y penalización.
- `-- --autostart --gpsprobe`: valida que el GPS no empiece con un cambio de
  sentido en la misma calle.
- `-- --random-city`: genera una variante con otra semilla de edificios.
- `-- --theme=casco_antiguo`: fuerza el ambiente de iluminación para probar.
- `tools/inspect_glb.gd`: imprime la jerarquía del GLB.
- `tools/blender_build_taxi.py`: regenera el taxi con Blender 4.4.
  `blender -b -P tools/blender_build_taxi.py`.

## Exportar a Android

1. Instala las plantillas de exportación de Godot 4.7 y el Android Build
   Template (Project > Install Android Build Template).
2. Configura SDK/NDK y keystore en *Editor Settings > Export > Android*.
3. *Project > Export > Add > Android*, elige el nombre de paquete y exporta.

El proyecto ya está en horizontal, con renderer Mobile, touch emulation y HUD
adaptativo. En móvil se usa FXAA en lugar de MSAA y se recortan luces, tráfico
y lluvia desde `src/gfx/quality_manager.gd`.
