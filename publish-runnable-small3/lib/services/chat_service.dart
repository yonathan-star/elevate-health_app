import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'local_kb.dart';

class ChatService {
  static const String botName = 'Elevate';
  static const _apiKeyPref = 'openai_api_key';

  static Future<void> setApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiKeyPref, key.trim());
  }

  static Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiKeyPref);
  }

  static Future<Map<String, dynamic>> getReplyStructured(String message) async {
    // Use the built-in rule-based local responder only (no API).
    // If you later want to enable a remote LLM, change this method.
    final local = _localReply(message);
    // If the compact local KB has a short canned answer, prefer it
    final kb = LocalKB.query(message);
    if (kb != null && kb.isNotEmpty) {
      return {'text': kb, 'choices': []};
    }
    return local;
  }

  static Map<String, dynamic> _localReply(String message) {
    final m = message.toLowerCase().trim();
    // Direct answers for common foods
    final foodFacts = <String, Map<String, String>>{
      'can of coke': {
        'sugar':
            'A 12 oz (355 ml) can of Coca-Cola contains about 39 grams of sugar.',
        'source':
            'https://www.coca-colaproductfacts.com/en/coca-cola/products/coca-cola/',
      },
      'can of soda': {
        'sugar': 'Most 12 oz cans of regular soda have 35–40 grams of sugar.',
        'source':
            'https://www.cdc.gov/nutrition/data-statistics/know-your-limit-for-added-sugars.html',
      },
      'banana': {
        'sugar':
            'A medium banana has about 14 grams of sugar (natural, not added).',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/173944/nutrients',
      },
      'apple': {
        'sugar': 'A medium apple contains about 19 grams of natural sugar.',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/1102647/nutrients',
      },
      'orange juice': {
        'sugar':
            'One cup (240 ml) of orange juice has about 21 grams of sugar.',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/1102627/nutrients',
      },
      'snickers': {
        'sugar':
            'A regular Snickers bar (52g) contains about 27 grams of sugar.',
        'source': 'https://www.snickers.com/nutrition',
      },
      'kitkat': {
        'sugar': 'A standard KitKat bar (42g) has about 21 grams of sugar.',
        'source':
            'https://www.hersheyland.com/kitkat/products/kit-kat-milk-chocolate-bar-1-5-oz.html',
      },
      'yogurt': {
        'sugar':
            'Flavored yogurt can have 15–25 grams of sugar per serving. Plain Greek yogurt has much less (about 4g).',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/173418/nutrients',
      },
      'granola bar': {
        'sugar':
            'Many granola bars have 8–12 grams of sugar per bar. Always check the label.',
        'source':
            'https://www.cdc.gov/nutrition/data-statistics/know-your-limit-for-added-sugars.html',
      },
      'gatorade': {
        'sugar':
            'A 20 oz (591 ml) bottle of Gatorade has about 34 grams of sugar.',
        'source': 'https://www.gatorade.com/products/thirst-quencher',
      },
      'sweet tea': {
        'sugar':
            'A 16 oz (475 ml) sweet tea can have 33 grams of sugar or more.',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/1102642/nutrients',
      },
      'starbucks frappuccino': {
        'sugar':
            'A 16 oz (Grande) Starbucks Mocha Frappuccino has about 47 grams of sugar.',
        'source': 'https://www.starbucks.com/menu/product/406/hot',
      },
      'cereal': {
        'sugar':
            'Sugary cereals can have 10–18 grams of sugar per serving. Check the label for your brand.',
        'source':
            'https://www.cdc.gov/nutrition/data-statistics/know-your-limit-for-added-sugars.html',
      },
      'oatmeal': {
        'sugar':
            'Plain oatmeal has less than 1g sugar. Flavored packets can have 10–15g added sugar.',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/1102643/nutrients',
      },
      'milk': {
        'sugar':
            'One cup (240 ml) of milk has about 12 grams of natural sugar (lactose).',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/1102607/nutrients',
      },
      'honey': {
        'sugar': 'One tablespoon of honey has about 17 grams of sugar.',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/169910/nutrients',
      },
      'agave': {
        'sugar': 'One tablespoon of agave syrup has about 16 grams of sugar.',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/1102639/nutrients',
      },
      'chocolate milk': {
        'sugar':
            'One cup (240 ml) of chocolate milk has about 24 grams of sugar.',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/1102608/nutrients',
      },
      'sports drink': {
        'sugar': 'Sports drinks often have 20–35 grams of sugar per bottle.',
        'source':
            'https://www.cdc.gov/nutrition/data-statistics/know-your-limit-for-added-sugars.html',
      },
      'energy drink': {
        'sugar': 'Energy drinks can have 25–30 grams of sugar per can.',
        'source':
            'https://www.cdc.gov/nutrition/data-statistics/know-your-limit-for-added-sugars.html',
      },
      'ice cream': {
        'sugar':
            'A half-cup serving of vanilla ice cream has about 14 grams of sugar.',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/1102645/nutrients',
      },
      'cookie': {
        'sugar': 'One chocolate chip cookie has about 10 grams of sugar.',
        'source':
            'https://fdc.nal.usda.gov/fdc-app.html#/food-details/1102646/nutrients',
      },
      'cake': {
        'sugar': 'A slice of frosted cake can have 30–50 grams of sugar.',
        'source':
            'https://www.cdc.gov/nutrition/data-statistics/know-your-limit-for-added-sugars.html',
      },
      'candy': {
        'sugar':
            'Candy varies, but a fun-size bar is usually 8–12 grams of sugar.',
        'source':
            'https://www.cdc.gov/nutrition/data-statistics/know-your-limit-for-added-sugars.html',
      },
      // More foods can be added here
    };
    for (final entry in foodFacts.entries) {
      if (m.contains(entry.key)) {
        return {
          'text': entry.value['sugar'] ?? '',
          'choices': [
            {
              'label': 'Show source',
              'action': 'source',
              'payload': entry.value['source'] ?? '',
            },
          ],
        };
      }
    }

    // Direct answers for diabetes symptoms
    if (m.contains('symptoms of diabetes') || m.contains('signs of diabetes')) {
      return {
        'text':
            'Common symptoms of diabetes include frequent urination, excessive thirst, unexplained weight loss, fatigue, blurred vision, and slow-healing wounds. If you notice these, consult a healthcare provider. (Source: American Diabetes Association)',
        'choices': [
          {
            'label': 'Learn more',
            'action': 'source',
            'payload': 'https://www.diabetes.org/diabetes/symptoms',
          },
        ],
      };
    }
    if (m.contains('can sugar cause diabetes')) {
      return {
        'text':
            'Eating sugar itself does not directly cause diabetes, but a diet high in added sugars can lead to weight gain and increase the risk of type 2 diabetes. (Source: CDC)',
        'choices': [
          {
            'label': 'Learn more',
            'action': 'source',
            'payload':
                'https://www.cdc.gov/diabetes/library/spotlights/diabetes-and-sugar.html',
          },
        ],
      };
    }
    if (m.contains('is fruit bad for diabetes')) {
      return {
        'text':
            'Whole fruits are generally safe for people with diabetes in moderation. They contain fiber, which helps slow sugar absorption. Limit fruit juice and dried fruit, which are higher in sugar. (Source: American Diabetes Association)',
        'choices': [
          {
            'label': 'Learn more',
            'action': 'source',
            'payload':
                'https://www.diabetes.org/healthy-living/recipes-nutrition/eating-well/fruits-and-diabetes',
          },
        ],
      };
    }
    if (m.contains('can i reverse diabetes')) {
      return {
        'text':
            'Type 2 diabetes can sometimes be put into remission with weight loss, healthy eating, and exercise. Type 1 diabetes cannot be reversed. Always follow your doctor’s advice. (Source: Diabetes UK)',
        'choices': [
          {
            'label': 'Learn more',
            'action': 'source',
            'payload':
                'https://www.diabetes.org.uk/diabetes-the-basics/can-diabetes-be-cured',
          },
        ],
      };
    }
    if (m.contains('is brown sugar healthier')) {
      return {
        'text':
            'Brown sugar and white sugar are nutritionally very similar. Brown sugar contains a small amount of minerals, but it is not healthier than white sugar. (Source: NHS)',
        'choices': [
          {
            'label': 'Learn more',
            'action': 'source',
            'payload':
                'https://www.nhs.uk/live-well/eat-well/food-types/sugar-in-food/',
          },
        ],
      };
    }
    if (m.contains('is coconut sugar healthy')) {
      return {
        'text':
            'Coconut sugar contains some minerals and fiber, but it is still an added sugar and should be used in moderation.',
        'choices': [],
      };
    }
    if (m.contains('is sugar addictive')) {
      return {
        'text':
            'Sugar can trigger reward pathways in the brain, making you crave more, but it is not considered physically addictive like drugs or alcohol.',
        'choices': [],
      };
    }
    if (m.contains('how to quit sugar')) {
      return {
        'text':
            'To quit sugar, reduce intake gradually, replace sugary snacks with healthy options, and read labels to spot hidden sugars. Cravings usually decrease after a few weeks.',
        'choices': [],
      };
    }
    if (m.contains('is diet soda healthy')) {
      return {
        'text':
            'Diet sodas are sugar-free but contain artificial sweeteners. They are lower in calories but may not be healthier overall. Water is the best choice.',
        'choices': [],
      };
    }
    if (m.contains('is sugar in fruit bad')) {
      return {
        'text':
            'Sugar in whole fruit is natural and comes with fiber, vitamins, and minerals. It is not bad for most people when eaten in moderation.',
        'choices': [],
      };
    }
    // (already declared at the top)
    // Expanded Q&A for Elevate
    if (m.contains('glycemic index') || m.contains('gi')) {
      return {
        'text':
            'The glycemic index (GI) measures how quickly foods raise blood sugar. Low-GI foods (like whole grains, beans, and most fruits/veggies) are better for steady energy and blood sugar control.',
        'choices': [],
      };
    }
    if (m.contains('artificial sweetener') ||
        m.contains('aspartame') ||
        m.contains('stevia') ||
        m.contains('sucralose')) {
      return {
        'text':
            'Artificial sweeteners (like aspartame, sucralose, and stevia) are low- or no-calorie sugar substitutes. They don’t raise blood sugar, but some people prefer to limit them. Moderation is key.',
        'choices': [],
      };
    }
    if (m.contains('read label') || m.contains('nutrition label')) {
      return {
        'text':
            'To check for sugar, look at the Nutrition Facts label under “Total Sugars” and “Added Sugars.” Ingredients like sucrose, glucose, fructose, corn syrup, and honey are all sugars.',
        'choices': [],
      };
    }
    if (m.contains('exercise') ||
        m.contains('workout') ||
        m.contains('activity')) {
      return {
        'text':
            'Exercise helps your body use sugar for energy and improves insulin sensitivity. Aim for at least 30 minutes of moderate activity most days. Even a walk helps!',
        'choices': [],
      };
    }
    if (m.contains('motivation') ||
        m.contains('struggle') ||
        m.contains('hard')) {
      return {
        'text':
            'Staying motivated is tough! Celebrate small wins, track your progress, and remember your reasons for cutting sugar. You’re not alone—every step counts!',
        'choices': [],
      };
    }
    if (m.contains('fruit')) {
      return {
        'text':
            'Fruit contains natural sugars, but also fiber, vitamins, and antioxidants. Whole fruits are a healthy choice—just watch portion sizes if you’re tracking sugar closely.',
        'choices': [],
      };
    }
    if (m.contains('difference between type 1 and type 2')) {
      return {
        'text':
            'Type 1 diabetes is an autoimmune condition where the body doesn’t make insulin. Type 2 is more common and often related to lifestyle, where the body becomes resistant to insulin. Both require careful blood sugar management.',
        'choices': [],
      };
    }
    if (m.contains('can i eat') && m.contains('diabetes')) {
      return {
        'text':
            'With diabetes, you can eat most foods in moderation. Focus on whole grains, lean proteins, healthy fats, and lots of veggies. Limit added sugars and refined carbs. Always follow your doctor’s advice.',
        'choices': [],
      };
    }
    if (m.contains('how to reduce sugar')) {
      return {
        'text':
            'To reduce sugar: drink water instead of soda, choose unsweetened snacks, cook at home, and read labels for hidden sugars. Gradually cutting back helps your taste buds adjust.',
        'choices': [],
      };
    }
    if (m.contains('is honey healthy') || m.contains('is agave healthy')) {
      return {
        'text':
            'Honey and agave are natural sweeteners, but they still count as added sugars. Use them sparingly—your body processes them much like table sugar.',
        'choices': [],
      };
    }
    if (m.contains('how to avoid sugar')) {
      return {
        'text':
            'To avoid sugar: cook at home, read labels, choose whole foods, and swap sugary drinks for water or unsweetened tea. Planning snacks ahead helps too!',
        'choices': [],
      };
    }
    // Removed duplicate assignment of m

    final howMuchMatch = RegExp(
      r'how much sugar in (?:a |an |the )?(.+)',
      caseSensitive: false,
    ).firstMatch(message);
    if (howMuchMatch != null) {
      final foodQuery = howMuchMatch.group(1)?.trim() ?? message;
      return {
        'text':
            'Let me search for "$foodQuery" — tap Search to see matches or Scan to scan a barcode.',
        'choices': [
          {
            'label': 'Search "$foodQuery"',
            'action': 'search',
            'payload': foodQuery,
          },
          {'label': 'Scan barcode', 'action': 'scan'},
        ],
      };
    }

    if (m.contains('scan') || m.contains('barcode')) {
      return {
        'text': 'I can open the scanner for you to scan a product barcode.',
        'choices': [
          {'label': 'Open scanner', 'action': 'scan'},
        ],
      };
    }

    if (m.contains('limit') || m.contains('goal')) {
      return {
        'text':
            'Your daily sugar limit is configurable in settings. A common recommendation is about 25 g for added sugars, but you can set what fits you.',
        'choices': [],
      };
    }

    if (m.contains('craving') || m.contains('help') || m.contains('stop')) {
      return {
        'text':
            'Try drinking water, going for a 5-minute walk, or having a protein-rich snack — these often help reduce cravings.',
        'choices': [],
      };
    }

    if (m.contains('diabetes')) {
      return {
        'text':
            'Managing diabetes means keeping blood sugar stable. Track your sugar intake, eat balanced meals, and consult your healthcare provider for personal advice. I can help you estimate sugar in foods and log your intake.',
        'choices': [
          {'label': 'How to track sugar?', 'action': 'none'},
          {'label': 'Healthy snacks', 'action': 'none'},
        ],
      };
    }

    if (m.contains('healthy') || m.contains('snack')) {
      return {
        'text':
            'Some healthy, low-sugar snacks: nuts, cheese, veggies with hummus, Greek yogurt, or a boiled egg. Fruit is good in moderation!',
        'choices': [],
      };
    }

    if (m.contains('symptom') || m.contains('sign of high sugar')) {
      return {
        'text':
            'Common symptoms of high blood sugar: thirst, frequent urination, fatigue, and blurred vision. If you feel unwell, consult a healthcare professional.',
        'choices': [],
      };
    }

    if (m.contains('hello') || m.contains('hi') || m.contains('hey')) {
      return {
        'text':
            'Hi! I\'m $botName — I can help with sugar tracking tips, scanning food, or estimating sugar amounts. Ask me "How much sugar in a can of soda?" or tap Scan.',
        'choices': [
          {'label': 'Scan barcode', 'action': 'scan'},
          {'label': 'Search food', 'action': 'search'},
        ],
      };
    }

    if (m.contains('what is sugar') || m.contains('types of sugar')) {
      return {
        'text':
            'Sugar is a type of carbohydrate. Common types: glucose, fructose, sucrose, lactose. Added sugars are those put in foods during processing. Limiting added sugar is best for health.',
        'choices': [],
      };
    }

    return {
      'text':
          'I can help with sugar, diabetes, and healthy eating. Try asking "How much sugar in a <food>?" or "What are healthy snacks?" or use the choices below.',
      'choices': [
        {'label': 'Scan barcode', 'action': 'scan'},
        {'label': 'Search food', 'action': 'search'},
      ],
    };
  }

  // ChatService is local-first; no remote LLM call is used.
}
