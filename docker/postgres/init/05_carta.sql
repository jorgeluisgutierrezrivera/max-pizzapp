-- ============================================================================
-- Max Pizzapp — La carta de Max's Pizzas
--
-- QUÉ ES REAL Y QUÉ NO
--   PIZZAS:   las 15 del catálogo del local (WhatsApp Business, 23-sep-2026), con
--             sus ingredientes. Los PRECIOS son los del catálogo, CONFIRMADOS por
--             la dueña el 25-sep-2026. Todas llevan masa casera y salsa de la
--             casa; la descripción dice solo lo que cambia.
--   BEBIDAS:  las REALES, con sus precios, dadas por el autor el 7-oct-2026 (D-72).
--             Son genéricas: agua, jugo y soda, y la soda por tamaño. La marca de la
--             soda (Coca-Cola, Fanta o Sprite) y el sabor del jugo NO se registran: la
--             vendedora los pregunta al entregar, que es en el momento de la venta. La
--             soda personal es la «mini», de menos de 200 ml.
--   EXTRAS:   los del local, con un solo precio para cualquier pizza. Se cargaron
--             como provisionales y la dueña CONFIRMÓ los cuatro, sin cambios, el
--             2-dic-2026 (tarjeta 20). El catálogo del local no los muestra.
--   IMÁGENES: las pizzas usan las fotos del local, preparadas con
--             scripts/preparar-fotos.py (.webp); las bebidas, un dibujo genérico por
--             tipo (scripts/dibujar-carta.py). La base guarda solo el nombre del archivo.
--
-- LAS BEBIDAS FICTICIAS TOMARON SU NOMBRE REAL (D-73)
--   Hasta el 7-oct la carta tenía tres bebidas ficticias, que ya aparecen en pedidos.
--   Eran el mismo producto con un nombre provisional, así que se renombran en lugar de
--   crear otras:
--     Agua mineral 600 ml  ->  Agua 500 ml
--     Jugo natural 1 L     ->  Jugo 1 L
--     Gaseosa 2 L          ->  Soda 2 L   (de Bs 18 a Bs 20)
--   Los pedidos que ya las llevan no cambian lo que se cobró: cada línea guarda su
--   precio (D-27). Cada cambio se hace solo si el nombre viejo existe y el nuevo todavía
--   no, así que en una base nueva o ya renombrada no hace nada.
--
-- LAS REGLAS QUE SIGUE (D-27, D-28)
--   Solo pizzas enteras, de un sabor o de dos mitades. Una pizza de dos mitades
--   cuesta (precio A + precio B) / 2: el precio de cada mitad no se guarda, se
--   calcula. Un extra tiene un solo precio para cualquier pizza.
--   Las especialidades armadas por sectores (Dos estaciones, Tres estaciones y
--   Criolla española, que fusiona dos especiales con ingredientes criollos) son
--   pizzas con nombre y PRECIO PROPIO: no se cobran por mitades. La regla de las
--   mitades es para cuando el cliente combina dos sabores de la carta.
--
-- CUÁNDO SE EJECUTA
--   En una instalación nueva, sola, después de 04_solo_enteras_y_extras.sql: usa la
--   categoría «extra» y la descripción que agrega la 04. En una base que ya existe:
--     docker exec -i maxpizzapp-bd sh -c \
--       'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' \
--       < docker/postgres/init/05_carta.sql
--   Se puede ejecutar las veces que haga falta: un producto que ya existe (por su
--   nombre) se actualiza con los datos de este archivo, sin duplicarse. Lo único que
--   NO se toca es «disponible»: un producto marcado agotado en la base sigue
--   agotado aunque se vuelva a cargar la carta.
-- ============================================================================

BEGIN;

-- Las ficticias, con su nombre real (D-73). Antes de cargar la carta: si no, la carga las
-- crearía como productos nuevos y quedarían dos para la misma bebida.
UPDATE producto AS p
   SET nombre = r.nuevo
  FROM (VALUES ('Agua mineral 600 ml', 'Agua 500 ml'),
               ('Jugo natural 1 L',    'Jugo 1 L'),
               ('Gaseosa 2 L',         'Soda 2 L')) AS r (viejo, nuevo)
 WHERE p.nombre = r.viejo
   AND NOT EXISTS (SELECT 1 FROM producto WHERE nombre = r.nuevo);

INSERT INTO producto (nombre, categoria, precio, descripcion, imagen) VALUES
    -- Pizzas: las del catálogo del local, con los precios confirmados por la dueña
    ('Carnívora',          'pizza', 60.00, 'Doble queso, peperoni y carne',                                             'carnivora.webp'),
    ('Champiñones',        'pizza', 50.00, 'Doble queso, jamón y champiñones',                                          'champinones.webp'),
    ('Choclo',             'pizza', 45.00, 'Doble queso, jamón y choclo',                                               'choclo.webp'),
    ('Clásica',            'pizza', 45.00, 'Doble queso, jamón y aceituna',                                             'clasica.webp'),
    ('Criolla española',   'pizza', 65.00, 'Queso criollo, mozzarella, chorizo ahumado, carne especial y choclo',       'criolla-espanola.webp'),
    ('Cuatro quesos',      'pizza', 55.00, 'Queso criollo, mozzarella, queso azul y cheddar',                           'cuatro-quesos.webp'),
    ('Dos estaciones',     'pizza', 50.00, 'Queso criollo, mozzarella, jamón, choclo y peperoni',                       'dos-estaciones.webp'),
    ('Española',           'pizza', 60.00, 'Queso criollo, mozzarella, chorizo ahumado y choclo',                       'espanola.webp'),
    ('Hawaiana',           'pizza', 50.00, 'Doble queso, jamón y piña caramelizada',                                    'hawaiana.webp'),
    ('La Malcriada',       'pizza', 60.00, 'Doble queso, peperoni, carne especial de la casa, choclo, parmesano y albahaca fresca', 'la-malcriada.webp'),
    ('Napolitana',         'pizza', 40.00, 'Doble queso, jamón y tomate en rodajas',                                    'napolitana.webp'),
    ('Peperoni',           'pizza', 50.00, 'Doble queso, jamón y peperoni',                                             'peperoni.webp'),
    ('Salame',             'pizza', 45.00, 'Doble queso y salame',                                                      'salame.webp'),
    ('Tres estaciones',    'pizza', 50.00, 'Doble queso, peperoni, salame y choclo',                                    'tres-estaciones.webp'),
    ('Vegetariana',        'pizza', 45.00, 'Doble queso, choclo y aceituna',                                            'vegetariana.webp'),
    -- Bebidas: las reales (D-72). La app las ordena por tipo y, dentro, por precio (D-74)
    ('Agua 500 ml',          'bebida',  6.00, NULL, 'agua-mineral.png'),
    ('Jugo 1 L',             'bebida', 15.00, NULL, 'jugo-natural.png'),
    ('Soda personal (mini)', 'bebida',  3.00, NULL, 'gaseosa.png'),
    ('Soda 1 L',             'bebida', 10.00, NULL, 'gaseosa.png'),
    ('Soda 1,5 L',           'bebida', 15.00, NULL, 'gaseosa.png'),
    ('Soda 2 L',             'bebida', 20.00, NULL, 'gaseosa.png'),
    -- Extras: confirmados por la dueña el 2-dic, un solo precio para cualquier pizza
    ('Extra choclo',   'extra',  5.00, NULL, NULL),
    ('Extra jamón',    'extra',  8.00, NULL, NULL),
    ('Extra peperoni', 'extra', 10.00, NULL, NULL),
    ('Extra queso',    'extra',  8.00, NULL, NULL)
ON CONFLICT (nombre) DO UPDATE SET
    categoria   = EXCLUDED.categoria,
    precio      = EXCLUDED.precio,
    descripcion = EXCLUDED.descripcion,
    imagen      = EXCLUDED.imagen;

COMMIT;
