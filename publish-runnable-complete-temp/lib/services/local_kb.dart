class LocalKB {
  // Small domain-specific knowledge base for canned answers.
  static final List<Map<String, String>> _faqs = [
    {
      'q': 'what is a healthy daily sugar limit',
      'a':
          'A common recommendation for added sugars is about 25 g per day, but individual goals may vary.',
    },
    {
      'q': 'how to stop sugar cravings',
      'a':
          'Try drinking water, having a protein-rich snack, going for a short walk, or brushing your teeth to reset taste.',
    },
    {
      'q': 'how to scan a barcode',
      'a':
          'Tap the scanner icon on the sugar input card or in Elevate to open the barcode scanner and point your camera at the barcode.',
    },
  ];

  static String? query(String msg) {
    final m = msg.toLowerCase();
    for (final fa in _faqs) {
      if (m.contains(fa['q']!)) return fa['a'];
    }
    return null;
  }
}
