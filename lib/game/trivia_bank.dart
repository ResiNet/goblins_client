import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

class TriviaQuestion {
  const TriviaQuestion(this.q, this.options, this.answer);
  final String q;
  final List<String> options;
  final int answer;
}

/// Preguntas propias cargadas de assets/data/trivia.json.
class TriviaBank {
  TriviaBank(this.questions);
  final List<TriviaQuestion> questions;
  final _rng = Random();

  bool get isEmpty => questions.isEmpty;
  TriviaQuestion next() => questions[_rng.nextInt(questions.length)];

  static Future<TriviaBank> load() async {
    try {
      final raw = jsonDecode(await rootBundle.loadString('assets/data/trivia.json'));
      return TriviaBank([
        for (final e in (raw as List))
          if (e is Map && e['options'] is List && e['answer'] is int)
            TriviaQuestion(
              e['q'].toString(),
              [for (final o in (e['options'] as List)) o.toString()],
              e['answer'] as int,
            )
      ]);
    } catch (_) {
      return TriviaBank(const []);
    }
  }
}
