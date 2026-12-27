# Progreso

| Fase | Estado |
|---|---|
| 1. Mundo, movimiento, cámara, colisiones, táctil | Hecha |
| 2. Terrenos, interacción, parcelas | Hecha |
| 3. Agricultura | Hecha |
| 4. Inventario y herramientas | Hecha: herramientas y carretilla con 3 niveles que se ganan con práctica |
| 5. Ganadería y genética | Hecha: 8 especies con razas, corral, cría con herencia, ánimo y caballos de montar |
| 6. Economía | Hecha: oferta y demanda, eventos, pedidos, contratos, confianza y subastas |
| 7. Terrenos y construcción | Hecha: tierras por zonas, caminos, corrales, cinco edificios con niveles y cercas |
| 8. Maquinaria | Hecha: tractor que se maneja, 7 implementos, aspersores, invernadero y taller |
| 9. Industria | Hecha: 4 edificios, 12 recetas en cadena, trabajo por horas y en automático |
| 10. Progresión | Hecha: niveles, 5 especialidades y 20 habilidades, más misiones guiadas |
| 11. Interfaz, sonido, animación | Hecha: animaciones, partículas, voces, ayuda y ambiente |
| 12. Optimización y Android | Hecha en lo que se puede medir aquí. **Falta probar en teléfonos reales** |

## 0.14.2: espantapájaros en medio de lo sembrado
- El espantapájaros y el aspersor se ponen sobre una casilla sembrada. Si era semilla, vuelve a la mochila; no tapan lo listo para cosechar ni los frutales.
- Al moverlos o quitarlos, la casilla vuelve a quedar arada.

## 0.14.1: área del espantapájaros
- Lo que cuida se ve en el suelo, en naranja, al llevar azadón o semillas, al colocar uno o al estar junto a él. Varias áreas juntas forman una sola.

## 0.14.0: pájaros, espantapájaros, diario y carretera a la casa
- La carretera de asfalto llega hasta la casa: por ahí vino el protagonista de la ciudad.
- Se fue doña Carmen. La historia la cuenta el diario de don Francisco, en un atril junto a la casa.
- Parvadas: de 7:00 a 18:00 y sin lluvia, bajan de repente y cada pájaro come una semilla por hora (máximo 3 horas). Huyen al acercarse. No llegan el primer día ni comen lo que ya creció.
- El espantapájaros es un edificio: se compra, se mueve, se mejora (cuida 5, 8 o 12 casillas a cada lado) y cabe entre los cultivos.

## 0.13.1: caminos solo donde tú quieras
- El rancho ya no trae caminos de tierra. Se ponen y se quitan con la herramienta Pisos; el de tierra es gratis.
- En una partida ya empezada también desaparecen los que venían de fábrica; los que puso el jugador se quedan.

## 0.13.0: río y puentes
- El río separa la casa de las cuatro tierras del otro lado. Desde el puente caído se compra la tierra de enfrente y el puente se arregla a la vista.
- La Orilla Dorada pasa al este, junto a un lago con palmeras. El Potrero ocupa todo el suroeste y tiene un charco.
- Las partidas anteriores también se pasan solas a este mapa.

## 0.12.0: rancho por zonas y pueblo aparte
- Dos mapas: el rancho (casa y ocho tierras con forma natural) y el pueblo, donde están todos los comercios. Se viaja por el letrero de la carretera o desde el mapa.
- Las tierras se abren al comprar una vecina. Cada una da una ventaja que la simulación aplica: cultivos más rápidos, animales que comen menos o bosque que vuelve a crecer.
- Se quitaron las ampliaciones por cuadros, San Isidro, Valle Verde, Llanos y la costa.
- Límites pintados en el suelo: amarillo en venta, verde propio, oscuro cerrado.
- Mapa nuevo con pestañas Rancho y Pueblo; tocar una tierra abre sus datos.
- Partidas anteriores: conservan dinero, objetos, misiones y todo lo que siga en tierra propia. Lo demás se muda o se paga. Queda una copia del archivo con `.antes`.

## 0.11.0: versión para PC
- Programa para Windows y Linux, pensado para Steam ([guía](STEAM.md)). Android sigue igual.
- Teclado y ratón: el cuadro sigue al ratón, clic trabaja, clic derecho camina, la rueda cambia de herramienta. Cada botón muestra su tecla.
- Control de consola: caminar, herramientas, menús con una flecha en pantalla. Las ayudas cambian solas entre teclado y control.
- Pausa: pantalla completa o ventana (F11), 30/60/144 y volumen por niveles. "Salir del juego" en la portada. Ayuda: pestañas Teclas y Control.
- Voces de vaca y oveja cambiadas por grabaciones de uso libre ([créditos](CREDITOS.md)).
- Arreglado: al ir de Pausa a Ayuda reaparecían los botones del juego detrás.
- Sin probar: el `.exe` en un Windows real y controles reales (se probaron simulados).

## 0.10.0: la historia de don Francisco y mapa grande
- **Mapa:** de 256 a 384 casillas por lado (2.25 veces más). Crece hacia el sur y el este sin mover nada, así las partidas viejas siguen igual. Cuatro regiones nuevas (Llanos del Sur, Valle Verde, San Isidro, Costa Serena con playa y mar), un segundo pueblo con dos compradores y cinco terrenos nuevos.
- **Carreteras de asfalto** rectas, con raya amarilla y blanca, entre los pueblos y las regiones. Los senderos secundarios siguen siendo de tierra.
- **Pisos:** la herramienta Camino ahora es Pisos: tierra, grava, madera, piedra, ladrillo, cemento y asfalto (`data/floors.json`). Se avanza 15% más rápido sobre piso firme.
- **Historia** (`data/story.json`, `src/story/`): introducción en láminas, doña Carmen, casa en ruinas que se repara, nueve tierras de don Francisco por recuperar, ocho capítulos y final. Una partida vieja ve la introducción, pero conserva su casa en buen estado.
- Probado además con una partida de la versión 0.4.1.

## 0.9.0: optimización y Android (fase 12)
- La hora de los cultivos se reparte entre fotogramas: con 2000 plantas pasa de 22 ms de golpe a 1.4 ms por fotograma en el equipo de pruebas.
- El guardado automático escribe en otro hilo. Al salir o minimizar sigue esperando a que termine.
- Ajuste "Fluidez": normal (60) o ahorrar batería (30).
- Comprobado en pantallas 4:3, 16:9 y 20:9, y con una partida guardada en la versión 0.4.1.
- El APK se genera en modo optimizado (release) con la misma firma, así que se instala encima sin perder la partida.
- Pendiente: medir en teléfonos reales, y resolver la licencia de dos voces antes de publicar (ver [créditos](CREDITOS.md)).

## 0.8.0: animales, ambiente y ayuda (fase 11)
- Patos (huevo), conejos (pelo), cabras (leche) y caballos, con razas, voz y refugio. Sus productos sirven en las fábricas.
- Los caballos se montan: más rápido que a pie. Al bajar vuelven solos a su corral.
- Ánimo: sube con comida, compañía, cosechas, refugio y caricias; cambia cuánto producen.
- Los animales respiran y duermen de noche; tierra, agua, hojas y astillas saltan al trabajar; humo del tractor, pétalos, hojas de otoño y luciérnagas.
- Ayuda con dos partes: qué significa cada marca y cómo se juega.

## 0.7.0: progresión (fase 10)
- Todo lo que se hace da experiencia en Agricultura, Ganadería, Comercio, Maquinaria o Industria.
- Cada nivel general da un punto. 20 habilidades, casi todas de 3 rangos: más cosecha, menos diésel, mejores precios, obras más rápidas... Los puntos no alcanzan para todo, así que hay que elegir.
- Se pueden repartir de nuevo pagando. Nada de lo que ya existía queda bloqueado.
- Botón de la estrella: se ilumina cuando hay puntos.

## 0.6.0: industria (fase 9)
- Molino, lechería, fábrica de alimentos e hilandería: trigo → harina → pan; leche → mantequilla y queso; fruta → mermelada; uva → jugo; lana y algodón → hilo → tela; girasol → aceite; maíz → pienso; y pastel, que junta varias cadenas.
- Trabajan por horas del juego, por tandas, con humo o aspas girando. Una burbuja avisa que hay algo que recoger.
- Con granero, lo hecho se guarda solo y "Repetir" sigue produciendo mientras haya ingredientes ahí.
- La calidad del producto es la media de lo que entra. Todo se vende en el mercado y los vecinos piden lo que puedas fabricar.
- Añadir una receta es una entrada en `data/recipes.json`.

## 0.5.0: maquinaria (fase 8)
- Tractor que se maneja con la palanca o tocando el destino. Tres niveles: más rápido, menos diésel y franjas de 3 o 5 casillas.
- Siete implementos: arado, sembradora, pipa de riego, cultivadora, fertilizadora, cosechadora y remolque. Siguen las mismas reglas que las herramientas.
- Diésel (Tienda y Herrería), desgaste y reparación. Descompuesto o sin diésel, no trabaja.
- Edificios nuevos: aspersor (riega solo, también dentro del invernadero), invernadero (se entra por la puerta y siempre es temporada) y taller (repara el tractor estacionado cerca).
- La versión sale bajo el icono, en la pantalla de inicio y en el nombre del APK (`tools_dev/version.py`).

## 0.4.1: práctica, cosechas para el ganado y árboles
- Fuera la piedra y el pico. Las herramientas ganan práctica al usarlas y Ulises las mejora por dinero y madera.
- Los edificios cuestan dinero y madera. La piedra guardada en partidas viejas se paga a $5; el nivel del pico pasa a la pala.
- Las rocas quedan solo como paisaje de la Sierra; nunca en terrenos.
- El macho puede cruzar 3 veces seguidas y recupera una cruza cada 8 horas.
- Las cosechas alimentan a los animales: +25% de producción y peso, o +50% si es su favorita. La hierba y el pienso solo quitan el hambre. El silo reparte la mezcla.
- Al tocar el comedero se elige qué echar.
- Semillas de árbol en la Tienda: abedul, pino y roble (madera, el doble que uno silvestre) y manzano, naranjo y duraznero (fruta). Siempre con una casilla libre alrededor.

## 0.4.0: construcción (fase 7)
- Granero (almacén común), silo (llena comederos), bomba de agua (llena bebederos y regadera), gallinero y establo (más espacio y producción, menos enfermedad). Tres niveles cada uno.
- Las obras cuestan dinero, madera y piedra, y tardan horas. Se pueden mover, mejorar y quitar (devuelve la mitad del material).
- Cercas que se pintan con el dedo, con puertas. Son barrera y adorno.
- Los edificios propios se vuelven translúcidos cuando tapan al jugador.
- Arrastrar el dedo rápido ya no deja casillas sin marcar.

## 0.3.2: corrales y voces
- Oveja y vaca suenan con grabaciones reales (ver [créditos](CREDITOS.md)).
- Un solo macho de fuera por corral; los hijos nacidos ahí se quedan, producen y cruzan.
- El menú del corral muestra lo producido, cuánto falta para lo próximo y botones para recoger todo o de un animal.

## 0.3.1: ampliaciones y modo desarrollador
- Se puede comprar el terreno que colinda con el propio, en cuadros de 12 x 10 que rellenan también las franjas entre terrenos. Cada compra sube 8% el precio de la siguiente. Se marca en amarillo al acercarse.
- Un corral puede ocupar dos terrenos propios vecinos.
- Modo desarrollador en Pausa: dinero infinito (no toca el dinero real), tiempo, clima, cultivos, animales, objetos, pedidos, viajes y sonidos. Al encenderlo guarda una copia de la partida para poder volver.
- Voz del cerdo rehecha como gruñido.

## 0.3.0: Fase 6, pedidos, contratos y subastas
- Libreta de pedidos desde cualquier lugar: los vecinos piden productos posibles según temporada, animales y mochila, con plazo y mejor paga que el mercado.
- Entrega en persona, también por partes. Lo entregado de un pedido vencido se paga a menos.
- Confianza por vecino (0 a 5): mejora la paga y abre contratos de 3 entregas con premio y multa.
- Subasta cada 4 días en la plaza, con puja en vivo contra vecinos: animales de buena raza, un terreno, y tus propios animales.
- Botón Guíame: flecha hasta el vecino.
- Los animales hacen su sonido solos, más fuerte cuanto más cerca, y se quejan más con hambre o sed. Voces rehechas para altavoz de teléfono.
- Tocar a un vecino que atiende tiene prioridad sobre quien solo pasea.

## 0.2.1: corrales a tu gusto
- Modo de colocar: arrastrar el corral, tocar la cerca para elegir la puerta, girar y confirmar. Sirve para corrales nuevos y para mover los que ya hay, con sus animales.
- Cada corral admite un solo tipo de animal, y se puede pasar un animal a otro corral.
- El azadón también quita el arado de la tierra vacía; la tierra recuerda su fertilidad.

## 0.2.0: Fase 5, animales y genética
- Corral de 6 x 6 que se arma en terreno propio, con cerca, entrada, comedero y bebedero.
- Gallinas, ovejas, cerdos y vacas: individuos con edad, peso, salud, hambre, sed y enfermedad. Dan huevo, lana y leche, o se venden por peso.
- Genética: dos copias por gen, herencia al azar, mutación, color recesivo dorado y efecto de cruzar parientes.
- Fermín ofrece animales distintos cada día y compra los tuyos; vender muchos seguidos baja el precio.
- Caminos: cada terreno propio se reparte en bancales con pasillos; la herramienta Camino los pone o quita. En el camino no se cultiva.
- Los postes desaparecen al comprar el terreno.
- Cuatro misiones nuevas.

## 0.1.5: pico y herramienta automática
- Nueva herramienta: pico, para las rocas. Las partidas anteriores lo reciben en la barra.
- Al tocar un árbol, roca o arbusto se usa sola la herramienta correcta.
- El herrero muestra cuánta madera y piedra llevas y dónde conseguirla; misión nueva de piedra.

## 0.1.4: marcas claras y terrenos protegidos
- Una ficha por casilla y la casilla pintada de su color: no se enciman en campos llenos.
- La herramienta filtra: con la regadera solo se marca la sed; con la hoz, maleza, listas y marchitas; con el remedio, enfermas.
- Se puede arar sobre flores, hierba alta y hongos.
- La maleza brota en casillas sueltas (1 de cada 20 al día) y no en todo el campo a la vez.
- No se tala, siega ni pica en terreno ajeno. Quedan libres el Bosque y la Sierra fuera de las parcelas.

## 0.1.3: los cultivos avisan qué necesitan
- Globo sobre cada planta: agua, maleza, enferma, lista o marchita, por orden de urgencia.
- Tierra con tres aspectos: seca, húmeda y recién regada.
- Resumen de toda la finca en pantalla; al tocarlo abre una guía (también en Pausa > Ayuda).
- El clima se lee junto a la fecha y se avisa cuando la lluvia riega.

## 0.1.2: tiendas claras y barra de 6
- Barra de 6 cuadros, más uno que abre la mochila. Desde ahí se elige qué ocupa la barra.
- Botón de precios (oferta y demanda) disponible en cualquier lugar.
- Las tiendas tienen nombre y se abren al tocarlas, a cualquier hora; el personaje rodea obstáculos para llegar.
- Si hay varias cosas cerca aparece un botón por cada una, sin que un vecino tape a otra.
- Flecha guía hacia el lugar del objetivo.

## 0.1.1: ajustes tras la primera prueba en teléfono
- Tocar cualquier casilla: el personaje camina y la trabaja. Arrastrar el dedo marca varias. El toque se ajusta si cae al lado.
- Barra de herramientas y semillas siempre visible; la herramienta elegida se ve en la mano.
- Un riego dura unos 3 días (antes 1), la regadera carga el doble y las plantas aguantan mucho más sin cuidado. Una gota avisa la sed.
- Zanahoria, trigo y papa crecen más rápido. Se puede sembrar sobre lo marchito.
- Sonido nocturno nuevo: brisa y grillos suaves.

## 0.1.0: primer prototipo
Primera versión jugable: mundo de siete regiones, 12 cultivos, día y noche, estaciones, clima, mercado dinámico, nueve parcelas y guardado.

## Pendiente conocido
- Sin medir en un teléfono real: fluidez, consumo y tamaño de los botones.
- Con miles de cultivos, el cálculo de cada hora conviene repartirlo entre fotogramas.
- La carretilla amplía la carga, pero aún no se ve en el mundo.
