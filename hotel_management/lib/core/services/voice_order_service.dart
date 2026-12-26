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

  static const Set<String> _fillerWords = {
    'please',
    'give',
    'me',
    'add',
    'order',
    'plate',
    'plates',
    'bowl',
    'bowls',
    'cup',
    'cups',
    'chahiye',
    'dya',
    'pahije',
    'dena',
    'ek',
    'don',
    'do',
    'teen',
    'char',
    'paach',
    'panch',
    'one',
    'two',
    'three',
    'four',
    'five',
  };

  static String _phoneticNorm(String input) {
    var s = input.toLowerCase().trim();
    s = s.replaceAll(RegExp(r'[^a-z0-9\u0900-\u097f]+'), '');
    // Collapse common Indian-English speech transcription variations
    s = s
        .replaceAll('ee', 'i')
        .replaceAll('oo', 'u')
        .replaceAll('aa', 'a')
        .replaceAll('ph', 'f')
        .replaceAll('sh', 's')
        .replaceAll('th', 't')
        .replaceAll('dh', 'd')
        .replaceAll('bh', 'b')
        .replaceAll('gh', 'g')
        .replaceAll('kh', 'k')
        .replaceAll(RegExp(r'(.)\1+'), r'$1');
    return s;
  }

  static int _editDistance(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    final prev = List<int>.generate(b.length + 1, (i) => i);
    final curr = List<int>.filled(b.length + 1, 0);
    for (var i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        curr[j] = [
          curr[j - 1] + 1,
          prev[j] + 1,
          prev[j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
      }
      for (var j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }

  /// Parses spoken/typed text like "2 Paneer Tikka, 1 Dal Tadka less spicy"
  /// against the hotel's live menu with phonetic + fuzzy matching.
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
      final rawTokens = seg.toLowerCase().split(RegExp(r'\s+'));
      int qty = 1;
      for (final tok in rawTokens.take(2)) {
        final numVal = int.tryParse(tok) ?? _wordNums[tok];
        if (numVal != null && numVal >= 1 && numVal <= 20) {
          qty = numVal;
          break;
        }
      }

      final spokenWords = rawTokens
          .where((t) => t.length >= 2 && !_fillerWords.contains(t) && int.tryParse(t) == null)
          .toList();
      final spokenNormWords = spokenWords.map(_phoneticNorm).where((w) => w.isNotEmpty).toList();

      MenuProduct? best;
      int bestScore = 0;
      final segLower = seg.toLowerCase();
      final segPhonetic = _phoneticNorm(segLower);

      for (final p in products) {
        if (p.isDisabled) continue;
        final name = p.name.toLowerCase();
        final local = (p.nameLocal ?? '').toLowerCase();
        int score = 0;

        if (segLower.contains(name) ||
            (local.isNotEmpty && segLower.contains(local))) {
          score = 120 + name.length;
        } else if (segPhonetic.contains(_phoneticNorm(name)) &&
            _phoneticNorm(name).length >= 3) {
          score = 100 + name.length;
        } else {
          final prodWords = name
              .split(RegExp(r'\s+'))
              .where((w) => w.length >= 2)
              .toList();
          for (final pw in prodWords) {
            if (segLower.contains(pw)) {
              score += 14 + pw.length;
              continue;
            }
            final pwNorm = _phoneticNorm(pw);
            if (pwNorm.length < 3) continue;
            for (final swNorm in spokenNormWords) {
              if (swNorm == pwNorm) {
                score += 14 + pw.length;
                break;
              }
              final maxDist = pwNorm.length >= 6 ? 2 : 1;
              if ((swNorm.length - pwNorm.length).abs() <= maxDist &&
                  _editDistance(swNorm, pwNorm) <= maxDist) {
                score += 10 + pw.length;
                break;
              }
            }
          }
          if (local.isNotEmpty) {
            for (final lw in local.split(RegExp(r'\s+'))) {
              if (lw.length >= 2 && segLower.contains(lw)) {
                score += 14;
              }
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
