import 'package:material_ui/material_ui.dart';

/// Qué objetivo necesita una carta al jugarla.
enum CardTarget {
  none, // se juega sin objetivo
  player, // un jugador vivo
  playerOrDragon, // un jugador o el Dragón (p. ej. Acusar)
  twoPlayers, // dos jugadores distintos (Enlazados)
  wizard, // se juega con game:wizardReplay copiando una carta ya jugada
  reactive, // no se juega desde la mano: se usa en respuesta a un evento (Vida extra, Rey)
  unknown, // carta sin capturar: se ofrece "sin objetivo" y el servidor valida
}

/// [cost]: oro que cuesta jugarla. null = desconocido, [variableCost] = varía (Mago).
class CardDef {
  const CardDef(this.id, this.name, this.desc, this.icon, this.color,
      {this.target = CardTarget.unknown, this.cost});
  final String id, name, desc;
  final IconData icon;
  final Color color;
  final CardTarget target;
  final int? cost;

  static const variableCost = -1;

  String get costLabel {
    final c = cost;
    if (c == null) return '';
    if (c == variableCost) return 'Coste variable';
    if (c == 0) return 'Gratis';
    return 'Coste: $c oro';
  }

  /// ¿Te alcanza el oro? (Si el coste es desconocido o variable, se deja intentar.)
  bool affordable(int gold) => cost == null || cost! < 0 || gold >= cost!;
}

/// Cartas confirmadas con capturas de tráfico y con las cartas físicas.
/// Los textos son resúmenes propios. Si el servidor envía una carta nueva,
/// [of] devuelve una definición genérica.
abstract final class CardCatalog {
  static const _defs = <CardDef>[
    CardDef('accuse', 'Acusar',
        'Gratis. Pone 1 acusación a un jugador (o al Dragón). Repetir sobre el mismo en un turno cuesta 3 de oro la 2ª y 5 la 3ª. Con 3 acusaciones se revela su rol y es eliminado.',
        Icons.report, Color(0xFFD9534F), target: CardTarget.playerOrDragon, cost: 0),
    CardDef('remove', 'Quitar acusación',
        'Quita 1 acusación a cualquier jugador (tú incluido). No salva a quien ya llegó a 3.',
        Icons.undo, Color(0xFF5BC0DE), target: CardTarget.player, cost: 2),
    CardDef('alchemist', 'Alquimista',
        'Quita todas las acusaciones de un jugador (tú incluido) y le da 2 de oro por cada una. No salva a quien ya llegó a 3.',
        Icons.science, Color(0xFF8E24AA), target: CardTarget.player, cost: 3),
    CardDef('cloak', 'Capa',
        'Un jugador (tú incluido) no puede recibir acusaciones hasta que empiece el siguiente día.',
        Icons.visibility_off, Color(0xFF7E57C2), target: CardTarget.player, cost: 3),
    CardDef('shield', 'Escudo',
        'Un jugador (tú incluido) bloquea 1 acusación futura. Los escudos se acumulan. Si está enlazado, no le salva cuando su pareja llega al límite.',
        Icons.shield, Color(0xFF42A5F5), target: CardTarget.player, cost: 3),
    CardDef('dagger', 'Daga',
        'Elimina a un jugador sin excepciones (ignora Capa y Escudo). Si está enlazado, su pareja también.',
        Icons.dangerous, Color(0xFF8E1B1B), target: CardTarget.player, cost: 8),
    CardDef('dragon', 'Dragón',
        'Quita la mitad del oro (redondeando abajo) a un jugador y la pone sobre el Dragón, que puede ser acusado. Quien lo elimine se queda el oro. No muere de noche y ninguna habilidad puede apuntarle.',
        Icons.local_fire_department, Color(0xFFEF6C00), target: CardTarget.player, cost: 2),
    CardDef('linked', 'Enlazados',
        'Eliges 2 jugadores (tú incluido): si uno es eliminado, el otro también. Jugarla de nuevo sustituye el par. La Capa protege solo a su portador.',
        Icons.link, Color(0xFF26A69A), target: CardTarget.twoPlayers, cost: 3),
    CardDef('reveal', 'Revelar',
        'Miras en secreto el rol de un jugador. Puedes decir la verdad, mentir o callar.',
        Icons.visibility, Color(0xFF00897B), target: CardTarget.player, cost: 7),
    CardDef('testify', 'Testificar',
        'Revelas tu rol públicamente al grupo (no recomendable siendo Goblin).',
        Icons.record_voice_over, Color(0xFF6D4C41), target: CardTarget.none),
    CardDef('council', 'Consejo',
        'Debate en grupo que decides cuándo acaba y votación en silencio (tú votas el último). El más votado recibe 2 acusaciones; empate: 1 cada uno.',
        Icons.groups, Color(0xFF5E8F4F), target: CardTarget.none, cost: 4),
    CardDef('draw', 'Robar',
        'Robas 2 cartas, te quedas 1 y das la otra a un jugador que tenga 3 cartas o menos.',
        Icons.style, Color(0xFF3F7CAC), target: CardTarget.none, cost: 1),
    CardDef('gold-chest', 'Cofre de oro', 'Gratis. El bote común gana 3 de oro de la bolsa.',
        Icons.inventory_2, Color(0xFFC9A227), target: CardTarget.none, cost: 0),
    CardDef('gold-coins', 'Monedas de oro', 'Gratis. El bote común gana 2 de oro de la bolsa.',
        Icons.paid, Color(0xFFC9A227), target: CardTarget.none, cost: 0),
    CardDef('robin-hood', 'Robin Hood',
        'Gratis. Robas 3 de oro a uno o varios jugadores, te quedas 1 y regalas 2 (2 a uno, o 1 a cada uno de dos).',
        Icons.swap_horiz, Color(0xFF2E7D32), target: CardTarget.none, cost: 0),
    CardDef('wizard', 'Mago',
        'Copia el efecto de cualquier carta jugada en esta partida (salvo el Mago) por 1 de oro menos que su coste (mínimo 0). Cofre y Monedas añaden 1 extra al bote.',
        Icons.auto_fix_high, Color(0xFF3949AB),
        target: CardTarget.wizard, cost: CardDef.variableCost),
    CardDef('extra-life', 'Vida extra',
        'Reactiva y oculta: cuando alguien llega a 3 acusaciones, pagas 5 de oro y su límite sube a 4 (máximo). Las acusaciones se mantienen.',
        Icons.favorite, Color(0xFFE91E63), target: CardTarget.reactive, cost: 5),
    CardDef('king', 'Rey',
        'Reactiva y oculta: cuando alguien llega a 3 acusaciones, pagas 7 de oro, su límite sube a 4 y se borran sus acusaciones.',
        Icons.star, Color(0xFFFFB300), target: CardTarget.reactive, cost: 7),
  ];

  static final Map<String, CardDef> _byId = {for (final d in _defs) d.id: d};

  static CardDef of(String id) =>
      _byId[id] ??
      CardDef(id, id, 'Carta desconocida.', Icons.help_outline, const Color(0xFF757575));

  static Iterable<CardDef> get all => _defs;
}
