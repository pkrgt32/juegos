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
384 x 384 casillas continuas, alrededor de minuto y medio de lado a lado en línea recta.

| Región | Atractivo | Vecino |
|---|---|---|
| Pueblo Encina | Tienda, mercado, tierras | Rosa, Tomás, Elena |
| Valle Agrícola | Finca inicial y dos lotes | Bruno paga +20% el grano |
| Bosque Umbrío | Madera, bayas, suelo humífero | Lía paga +25% la fruta; vende uva y manzano |
| Praderas del Este | Terreno grande y abierto | Fermín paga +15% la verdura |
| Sierra Alta | Madera de pino | Ulises mejora herramientas |
| Lagos Azules | Agua, vega fértil | Nadia vende arroz y sandía |
| Tierras Doradas | Fertilidad de hasta 95% | Zona avanzada, aún sin comerciante |
| Valle Verde | Suelo humífero al noreste | |
| Llanos del Sur | Terrenos enormes y planos | |
| San Isidro | Segundo pueblo | Jacinto paga +25% lo procesado; Olga paga +30% la fruta |
| Costa Serena | Playa, palmeras y mar | |

Nueve parcelas que fueron de don Francisco y cinco más, con precio según tamaño, fertilidad, agua, acceso, suelo y un índice que cambia cada día.
Además, el terreno pegado a lo propio se compra por ampliaciones; cada una cuesta 8% más que la anterior y revenderla deja 80% de lo pagado. El pueblo y los puestos no se venden.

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
