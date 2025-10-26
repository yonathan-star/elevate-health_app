class ClassifierConfig {
  static const String modelPath = 'assets/models/food_classifier.tflite';
  static const String labelsPath = 'assets/models/food_labels.txt';
  static const int inputSize = 224;
  static const double confidenceThreshold = 0.7;
  
  static const List<String> labels = [
    // TODO: Add your food labels here
    'apple',
    'banana',
    'orange',
    // ... add more labels
  ];
}