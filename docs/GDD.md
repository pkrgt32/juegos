# Farm Empire: documento de diseño

## Visión
Cansado de la vida de oficina, compras barato un rancho y al llegar descubres que te estafaron: está abandonado. Era el mejor de la zona cuando vivía don Francisco; sus hijos lo vendieron por partes. Hay que levantar la casa, recuperar sus nueve tierras, volver a producir y juntar una fortuna de $2,000,000. Cada decisión (qué sembrar, dónde, a quién vender y qué terreno comprar) ocurre en el mundo y tiene consecuencias.

**Pilares**
1. *Se hace en el terreno, no en el menú.* Arar, regar, talar y cosechar se ven y cambian el mundo.
2. *Todo se conecta.* Clima, suelo, calidad, oferta y precio son la misma cadena.
3. *Explorar paga.* Cada región tiene un comprador, recursos y tierras distintas.
4. *Respeta el tiempo del jugador.* Nada avanza con el juego cerrado.

## Ciclo de juego
- **Minuto:** arar, sembrar, regar, cosechar.
- **Día (6 min, configurable):** cuidar cultivos, vender al mejor comprador, dormir.
- **Estación (7 días):** cambian cultivos posibles, clima y precios.
- **Largo plazo:** comprar tierras, mejorar herramientas, ganado, máquinas, industria y especialidades.

## Mundo
Dos mapas separados por monte cerrado. Se pasa de uno a otro por el letrero de la carretera o desde el mapa. Al pueblo se va a pie o a caballo; el tractor se queda.

**Rancho:** un río lo parte en dos. De un lado, la casa con La Milpa, El Potrero, El Bosque y La Terraza; del otro, La Vega, La Pradera, La Orilla y La Tierra Dorada. Hay cuatro puentes caídos: cada uno se arregla al tener las dos tierras que une, y así queda. Solo se compra una tierra que toque alguna propia; las demás están sombreadas, con candado, y no se entra. Cada una ayuda de verdad en algo cuando es propia:

| Tierra | Precio base | Se abre con | Para qué sirve |
|---|---|---|---|
| Casa de don Francisco | propia | desde el inicio | Casa, primeros bancales |
| La Milpa Vieja | $700 | Casa de don Francisco | Buena para el grano: maíz y trigo crecen 25% más rápido. |
| El Potrero del Camino | $1,400 | Casa de don Francisco | Hay pasto: los animales de los corrales comen 30% menos. |
| El Claro del Bosque | $2,200 | Casa de don Francisco | Los árboles silvestres vuelven a crecer aunque sea tuyo: madera para siempre. |
| La Pradera Grande | $3,500 | Casa de don Francisco | El mejor pasto: los animales de los corrales comen 40% menos. |
| La Terraza Alta | $5,500 | El Claro del Bosque o El Potrero del Camino | Aire fresco: los árboles frutales, la uva y la fresa crecen 25% más rápido. |
| La Vega del Río | $8,500 | El Claro del Bosque o La Pradera Grande | Tierra mojada por el río: el arroz crece 40% más rápido. |
| La Orilla Dorada | $14,000 | La Pradera Grande o La Tierra Dorada | Sol y agua: sandía, tomate y algodón crecen 30% más rápido. |
| La Tierra Dorada | $24,000 | La Milpa Vieja o La Pradera Grande | La mejor tierra: todos los cultivos crecen 20% más rápido. |

El precio cambia cada día con un índice general. El bosque y la sierra abiertos se pueden talar aunque no sean propios.

**Pueblo Encina:** plaza con subastas, Tienda (Rosa), Mercado (Tomás), Terrenos (Elena), Molino (Bruno, +15% grano), Herrería (Ulises), Rancho de animales (Fermín, +15% verdura), Frutas del bosque (Lía), Pesca y semillas (Nadia), Exportadora (Jacinto, +25% procesado) y Frutería (Olga, +30% fruta).

## Cultivos y ganado
- El corral depende del campo: con hierba o pienso el animal vive; con cosechas produce y pesa más. Cada especie tiene dos favoritas en `data/animals.json` (`likes`). En invierno se usa lo guardado en el granero o el silo.
- Los árboles de madera se siembran en pasto propio y tardan de 4 a 6 días; los frutales van en tierra arada. Entre árbol y árbol queda una casilla libre.

## Herramientas
- Mejoran con el uso: cada una llena una barra de práctica con su propio trabajo; con la barra llena, el herrero la sube de nivel por dinero y madera. No hay minería.

## Agricultura
- **Crecimiento por hora** = agua x fertilidad x malezas x temporada x salud.
- La tierra se seca según la estación y el tipo de suelo; la lluvia riega.
- La cosecha gasta fertilidad. Se recupera con fertilizante o descanso.
- **Calidad** (normal, buena, excelente: x1, x1.25, x1.6) según el cuidado promedio, la fertilidad y la salud.
- Sin agua, enfermo o fuera de temporada, el cultivo pierde salud hasta marchitarse.
- Fresa, tomate, uva y manzano vuelven a producir.

## Ganadería
- **Individuo:** edad, peso, salud, comida, agua, enfermedad y dos copias por gen (tamaño, producción, fertilidad, resistencia y color).
- **Cría:** toma una copia al azar de cada progenitor, con mutación pequeña. Los parientes dan crías menos fértiles y resistentes. El dorado solo se ve con dos copias y vale 80% más.
- **Corral:** 12 de espacio (gallina 1, oveja y cerdo 2, vaca 3). La lluvia llena el bebedero. Un solo macho traído de fuera; los hijos nacidos ahí se quedan.
- **Descuido:** primero avisa, luego baja la salud; un animal aguanta varios días sin comida ni agua.

## Economía
Precio = base x (demanda / oferta)^0.8, entre x0.3 y x3. Vender sube la oferta, así que cada unidad abarata la siguiente; la región la absorbe en unos días. Fuera de temporada hay escasez. Seis eventos mueven categorías enteras. Cada comprador tiene gustos y dinero diario limitado, lo que obliga a repartir ventas y diversificar.

## Pedidos y subastas
- **Pedido:** cantidad, calidad mínima, plazo y pago fijo, alrededor de x1.45 del mercado. Solo se pide lo que da tiempo de producir. Máximo 4 a la vez.
- **Contrato:** 3 entregas cada 3 días, premio final y multa. Requiere confianza 1.
- **Subasta:** cada rival tiene un tope oculto cercano al valor real, así que comprar para revender no es negocio. Salir a media puja pierde el lote.
- Los números están en `data/deals.json`.

## Diseño previsto para las próximas fases
- **Construcción (7, hecha):** colocación libre por casillas en terrenos propios. Cuesta dinero, madera y horas de obra. Todo sale de `data/buildings.json`.
- **Maquinaria (8, hecha):** vehículos que se conducen y trabajan franjas usando las mismas reglas que las herramientas.
- **Industria (9, hecha):** recetas en datos; cada edificio procesa por horas del juego.
- **Progresión (10, hecha):** cinco especializaciones alimentadas por las mismas acciones que ya registran las misiones.
