import 'package:hotel_management/features/customer/hotel_menu/data/models/hotel_menu_models.dart';
import 'voice_order_service_stub.dart'
    if (dart.library.js_interop) 'voice_order_service_web.dart'
    as impl;

class ParsedVoiceDish {
  const ParsedVoiceDish({
    required this.product,
    required this.qty,
    this.cookingNote,
  });

  final MenuProduct product;
  final int qty;
  final String? cookingNote;
}

class VoiceOrderService {
  VoiceOrderService._();

  static bool get isSpeechSupported => impl.isWebSpeechSupported();

  static Future<String?> listenOnce({String lang = 'en-IN'}) =>
      impl.listenOnce(lang: lang);

  static const Map<String, int> _wordNums = {
    'ek': 1,
    'one': 1,
    'a': 1,
    'एक': 1,
    'don': 2,
    'do': 2,
    'two': 2,
    'दोन': 2,
    'दो': 2,
    'teen': 3,
    'three': 3,
    'तीन': 3,
    'char': 4,
    'four': 4,
    'चार': 4,
    'paach': 5,
    'panch': 5,
    'five': 5,
    'पाच': 5,
    'पाँच': 5,
  };

  /// Parses spoken/typed text like "2 Paneer Tikka, 1 Dal Tadka less spicy"
  /// against the hotel's live menu (supports English + regional `nameLocal`).
  static List<ParsedVoiceDish> parseSpokenOrder(
    String rawText,
    List<MenuProduct> products,
  ) {
    final text = rawText.trim();
    if (text.isEmpty || products.isEmpty) return const [];

    final lowerFull = text.toLowerCase();
    String? globalNote;
    if (lowerFull.contains('jain') ||
        lowerFull.contains('no onion') ||
        lowerFull.contains('no garlic') ||
        lowerFull.contains('बिना लसूण')) {
      globalNote = 'Jain (No Onion-Garlic)';
    } else if (lowerFull.contains('less spicy') ||
        lowerFull.contains('kam tikhat') ||
        lowerFull.contains('कम तिखट') ||
        lowerFull.contains('कम तीखा')) {
      globalNote = 'Less Spicy';
    } else if (lowerFull.contains('extra spicy') ||
        lowerFull.contains('jasta tikhat') ||
        lowerFull.contains('जास्त तिखट')) {
      globalNote = 'Extra Spicy';
    }

    final segments = text
        .split(RegExp(r'[,;\n]+|\band\b|\baani\b|\bआणि\b|\bऔर\b'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final results = <ParsedVoiceDish>[];
    for (final seg in segments) {
      final tokens = seg.toLowerCase().split(RegExp(r'\s+'));
      int qty = 1;
      if (tokens.isNotEmpty) {
        final numVal = int.tryParse(tokens.first) ?? _wordNums[tokens.first];
        if (numVal != null && numVal >= 1 && numVal <= 20) {
          qty = numVal;
        }
      }

      MenuProduct? best;
      int bestScore = 0;
      final segLower = seg.toLowerCase();
      for (final p in products) {
        if (p.isDisabled) continue;
        final name = p.name.toLowerCase();
        final local = (p.nameLocal ?? '').toLowerCase();
        int score = 0;
        if (segLower.contains(name) ||
            (local.isNotEmpty && segLower.contains(local))) {
          score = 100 + name.length;
        } else {
          final words = name
              .split(RegExp(r'\s+'))
              .where((w) => w.length >= 3)
              .toList();
          for (final w in words) {
            if (segLower.contains(w)) score += 10 + w.length;
          }
          if (local.isNotEmpty) {
            for (final w in local.split(RegExp(r'\s+'))) {
              if (w.length >= 2 && segLower.contains(w)) score += 12;
            }
          }
        }
        if (score > bestScore) {
          bestScore = score;
          best = p;
        }
      }

      if (best != null && bestScore >= 10) {
        results.add(
          ParsedVoiceDish(
            product: best,
            qty: qty,
            cookingNote: globalNote,
          ),
        );
      }
    }
    return results;
  }
}
