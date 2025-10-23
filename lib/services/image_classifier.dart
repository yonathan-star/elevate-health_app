import 'dart:math';
import 'classifier_config.dart';
import 'package:image/image.dart' as img;
import 'dart:typed_data';
// Note: rootBundle usage was part of the TFLite implementation. It's
// currently unused because we default to the DemoImageClassifier.
// tflite_flutter is optional and not included in pubspec currently. The
// DemoImageClassifier provides a working fallback. If you add
// tflite_flutter later, re-enable a real classifier here.

/// A minimal interface for image classification. This file contains a
/// demo implementation that returns a few common food labels with pseudo
/// confidence scores. Replace with a TFLite-based classifier for production.
class ImageLabel {
  final String label;
  final double score;
  ImageLabel(this.label, this.score);
}

abstract class ImageClassifier {
  Future<void> load();
  Future<List<ImageLabel>> classifyFromBytes(List<int> bytes, {String? model});
}

class DemoImageClassifier implements ImageClassifier {
  bool _loaded = false;

  @override
  Future<void> load() async {
    // simulate async model load
    await Future.delayed(const Duration(milliseconds: 200));
    _loaded = true;
  }

  @override
  Future<List<ImageLabel>> classifyFromBytes(List<int> bytes, {String? model}) async {
    if (!_loaded) await load();

    // deterministic pseudo-random based on image bytes length
    final seed = bytes.length;
    final rnd = Random(seed);

    final candidates = [
      "apple fruit",
      "blackberry fruit",
      "bell pepper",
      "corn",
      "peas",
      "cabbage",
      "zucchini",
      "eggplant",
      "sweet potato",
      "asparagus",
      "artichoke",
      "beet",
      "radish",
      "turnip",
      "celery",
      "mushroom",
      "garlic",
      "ginger",
      "rice",
      "bread",
      "pasta",
      "noodles",
      "oatmeal",
      "cereal",
      "tortilla",
      "bagel",
      "pita",
      "bun",
      "biscuit",
      "roll",
      "scone",
      "english muffin",
      "cornbread",
      "chicken",
      "beef",
      "pork",
      "fish",
      "shrimp",
      "egg",
      "turkey",
      "lamb",
      "sausage",
      "bacon",
      "ham",
      "meatball",
      "salmon",
      "tuna",
      "crab",
      "lobster",
      "duck",
      "veal",
      "milk",
      "cheese",
      "yogurt",
      "butter",
      "cream",
      "ice cream",
      "cottage cheese",
      "sour cream",
      "whipped cream",
      "pizza",
      "hamburger",
      "sandwich",
      "hot dog",
      "soup",
      "salad",
      "fries",
      "chips",
      "taco",
      "burrito",
      "wrap",
      "stew",
      "curry",
      "lasagna",
      "spaghetti",
      "fried rice",
      "sushi",
      "pancake",
      "waffle",
      "omelette",
      "toast",
      "dumpling",
      "spring roll",
      "roast chicken",
      "grilled cheese",
      "mashed potatoes",
      "scrambled eggs",
      "meatloaf",
      "chili",
      "shepherd's pie",
      "quiche",
      "fajitas",
      "sloppy joe",
      "pot roast",
      "chicken nuggets",
      "fish sticks",
      "mac and cheese",
      "chicken parmesan",
      "beef stew",
      "egg salad",
      "tuna salad",
      "coleslaw",
      "potato salad",
      "deviled eggs",
      "stuffed peppers",
      "cabbage rolls",
      "beef stroganoff",
      "chicken alfredo",
      "shrimp scampi",
      "chicken fried rice",
      "beef tacos",
      "chicken quesadilla",
      "vegetable stir fry",
      "cookie",
      "cake",
      "brownie",
      "donut",
      "muffin",
      "croissant",
      "pie",
      "pudding",
      "custard",
      "jelly",
      "jam",
      "honey",
      "chocolate",
      "candy",
      "granola bar",
      "ice pop",
      "marshmallow",
      "rice pudding",
      "apple pie",
      "banana bread",
      "lemon bar",
      "cheesecake",
      "carrot cake",
      "cinnamon roll",
      "shortbread",
      "macaron",
      "eclair",
      "tiramisu",
      "trifle",
      "sherbet",
      "fudge",
    ];

    final out = <ImageLabel>[];
    for (var i = 0; i < 3; i++) {
      final idx = rnd.nextInt(candidates.length);
      final score = 0.5 + rnd.nextDouble() * 0.5; // 0.5..1.0
      out.add(ImageLabel(candidates[idx], score));
    }

    // sort descending
    out.sort((a, b) => b.score.compareTo(a.score));
    return out;
  }
}

/// A TFLite-backed image classifier. This is a best-effort implementation
/// that expects a quantized MobileNet-style model in assets at
/// `assets/models/food_model.tflite` and `assets/models/labels.txt`.
/// If the model fails to load, the classifier will throw and callers
/// can fall back to DemoImageClassifier.
class TFLiteImageClassifier implements ImageClassifier {
  @override
  Future<void> load() async {
    throw StateError(
      'tflite_flutter not available; add it to pubspec to enable on-device inference',
    );
  }

  @override
  Future<List<ImageLabel>> classifyFromBytes(List<int> bytes, {String? model}) async {
    throw StateError(
      'tflite_flutter not available; add it to pubspec to enable on-device inference',
    );
  }
}

// --- Simple runtime classifier service ----------------------------------
// Expose a single classifier instance that callers can use. By default we
// use the DemoImageClassifier; when you add a real model (TFLite or
// remote), replace the instance via `setImageClassifier`.

/// Remote classifier that delegates to either a local proxy (recommended for
/// development) or the Hugging Face Inference API. It sends raw image bytes
/// with content-type application/octet-stream and expects a JSON array of
/// {"label":..., "score":...} in the response.
// Note: we set the pseudo classifier as the default runtime below.

/// Pseudo color-based classifier requested by the user:
/// - if image has significant red dominance => "apple" 99%
/// - if image has significant yellow dominance => "banana" 92%
/// - otherwise return 2-3 random options from demo candidates
class PseudoColorClassifier implements ImageClassifier {
  bool _loaded = false;

  @override
  Future<void> load() async {
    // no heavy load required
    _loaded = true;
  }

  @override
  Future<List<ImageLabel>> classifyFromBytes(List<int> bytes, {String? model}) async {
    if (!_loaded) await load();

    try {
  final image = img.decodeImage(Uint8List.fromList(bytes));
      if (image == null) {
        // can't decode -> fallback to demo
        return DemoImageClassifier().classifyFromBytes(bytes, model: model);
      }

      // Sample a downscaled grid to keep it fast
      final w = image.width;
      final h = image.height;
      final stepX = max(1, (w / 40).floor());
      final stepY = max(1, (h / 40).floor());

      int redCount = 0;
      int yellowCount = 0;
      int total = 0;

      for (int y = 0; y < h; y += stepY) {
        for (int x = 0; x < w; x += stepX) {
          total++;
          final dynamic p = image.getPixel(x, y);
          int r = 0, g = 0, b = 0;
          if (p is int) {
            // pixel is a 32-bit int in ARGB format
            r = (p >> 16) & 0xFF;
            g = (p >> 8) & 0xFF;
            b = p & 0xFF;
          } else {
            // Pixel may be a Pixel object from package:image; attempt dynamic access
            try {
              final dyn = p as dynamic;
              // common field names: r,g,b or red,green,blue
              if (dyn.r != null) {
                r = dyn.r as int;
                g = dyn.g as int;
                b = dyn.b as int;
              } else if (dyn.red != null) {
                r = dyn.red as int;
                g = dyn.green as int;
                b = dyn.blue as int;
              } else {
                // fallback: try toInt and bit-extract
                final asInt = dyn.toInt();
                r = (asInt >> 16) & 0xFF;
                g = (asInt >> 8) & 0xFF;
                b = asInt & 0xFF;
              }
            } catch (_) {
              // give up, default to black
              r = 0;
              g = 0;
              b = 0;
            }
          }

          // crude heuristics for red and yellow
          if (r > 150 && r > g + 40 && r > b + 40) redCount++;
          // yellow: high r and g, both significantly above blue
          if (r > 140 && g > 120 && r > b + 30 && g > b + 30 && (r - g).abs() < 60) yellowCount++;
        }
      }

      // thresholds relative to sampled pixels
      final redFrac = redCount / max(1, total);
      final yellowFrac = yellowCount / max(1, total);

      // Slightly more sensitive thresholds to reduce missed detections.
      if (redFrac > 0.10) {
        return [ImageLabel('apple', 0.99)];
      }
      if (yellowFrac > 0.10) {
        return [ImageLabel('banana', 0.92)];
      }

      // If neither color meets the threshold, only return apple/banana
      // as the user requested. Provide a deterministic, low-confidence
      // ordering so the UI still receives two candidates from this
      // classifier but nothing else.
      if (bytes.length % 2 == 0) {
        return [ImageLabel('apple', 0.60), ImageLabel('banana', 0.40)];
      } else {
        return [ImageLabel('banana', 0.60), ImageLabel('apple', 0.40)];
      }
    } catch (e) {
      // any decode error -> fallback
      return DemoImageClassifier().classifyFromBytes(bytes, model: model);
    }
  }
}

// Make PseudoColorClassifier the single runtime classifier as requested
ImageClassifier _pseudoClassifierInstance = PseudoColorClassifier();

ImageClassifier get imageClassifier => _pseudoClassifierInstance;

void setImageClassifier(ImageClassifier c) {
  // intentionally allow overrides but default is pseudo classifier
  _pseudoClassifierInstance = c;
}

/// Convenience helper that ensures the chosen classifier is loaded.
Future<void> ensureClassifierLoaded() async {
  await _pseudoClassifierInstance.load();
}
