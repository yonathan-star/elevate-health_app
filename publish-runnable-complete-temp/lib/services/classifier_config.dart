// Simple classifier config. Do NOT commit API keys to source control.
// To enable a remote classifier, set `hfApiKey` to your Hugging Face
// API token and `hfModel` to the model repo id (e.g. "username/model").
// Leave as null to use the local DemoImageClassifier.

const String hfApiKey =
    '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'; // Hugging Face API key
const String hfModel =
    'yonathangal/food-model-vit-single'; // Default model (used for backward compatibility)

// List of Hugging Face model repo IDs for ensemble prediction
const List<String> hfModels = [
  // General food models
  'prithivMLmods/Food-101-93M',
  'ewanlong/food_type_image_detection',
  'apple/image-classification-food101',
  'microsoft/resnet-50',
  'AventIQ-AI/Food-Classification-AI-Model',
  'Shresthadev403/food-image-classification',

  // Indian cuisine models
  'dima806/indian_food_image_detection',
  'rajistics/finetuned-indian-food',
  'Amrrs/indian-foods',

  // Japanese cuisine model (binary)
  'dima806/food_beverages_japan_image_detection',
  // Add more cuisine-specific models here as you find them
];
// Optional: a proxy endpoint you control that forwards image bytes to the
// chosen model. Example: 'https://my-proxy.example.com'
const String? classifierProxyUrl =
    'http://192.168.12.249:8080'; // ONNX server URL for real device access
// To select the model, add ?model=food_vision or ?model=fruits_resnet to the classify endpoint.
// Optional: a token the proxy expects in the `x-proxy-token` header.
const String? proxyAuthToken = null; // e.g. 'some-secret-token'

// You can change these at runtime or read them from secure storage if you
// prefer. For quick testing, set them here, then run `flutter pub get` and
// rebuild. Remember to remove keys before pushing to public repos.
