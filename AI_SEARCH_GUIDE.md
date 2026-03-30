# AI-Powered Symptom Search Guide

## Overview
Health Connect now features **AI-powered semantic search** that allows patients to describe their symptoms in natural language and get matched with the right medical specialist automatically.

### Key Features
- 🧠 **Semantic Understanding**: AI interprets symptoms like "my stomach hurts" → Gastroenterology
- 💬 **Natural Language**: Patients can type queries as they would speak them
- 🎯 **Smart Matching**: Automatically maps symptoms to 20+ medical specialties
- ⚡ **Real-time Analysis**: Powered by Google Gemini AI
- 🔄 **Fallback Support**: Gracefully handles AI errors with traditional search

---

## Architecture

### Components

#### 1. **AI Search Service** (`lib/core/ai_search_service.dart`)
```dart
class AISearchService {
  // Interprets symptoms and returns matching specialty
  Future<String?> interpretSymptoms(String query)
}
```

**Supported Specialties:**
- General Practice, Cardiology, Dermatology, Gastroenterology
- Pediatrics, Neurology, Orthopedics, Dental, Eye Care
- ENT, Psychiatry, Gynecology, Urology, Endocrinology
- Rheumatology, Nephrology, Oncology, Pulmonology
- Hematology, Allergy & Immunology, Infectious Disease
- Sports Medicine, Physical Therapy

#### 2. **Patient Home Page** (`lib/patient/patient_home_page.dart`)
- Enhanced search bar with AI badge
- Symptom input dialog
- Loading indicator during AI analysis
- Error handling and fallbacks

#### 3. **Doctor Search Results Page** (`lib/patient/doctor_search_results_page.dart`)
- Receives AI-detected specialty
- Filters doctors accordingly
- Displays original query for context

---

## User Flow

```
User clicks search bar
    ↓
Dialog opens with text input
    ↓
User types symptoms (e.g., "stomach pain")
    ↓
Clicks "Analyze" button
    ↓
Loading dialog shows "AI Analysis..."
    ↓
AI interprets symptoms → "Gastroenterology"
    ↓
Navigates to search results filtered by specialty
    ↓
Shows matching doctors
```

---

## Setup Instructions

### Prerequisites
1. **Google AI Studio API Key**
   - Visit: https://makersuite.google.com/app/apikey
   - Create a new API key for Gemini API
   - Copy the key

### Step 1: Configure API Key
Open `lib/core/ai_search_service.dart` and replace the placeholder:

```dart
static const String _apiKey = 'YOUR_GEMINI_API_KEY';
```

Replace with your actual key:
```dart
static const String _apiKey = 'AIzaSy...your-actual-key-here';
```

### Step 2: Dependencies
Already installed via `flutter pub get`:
```yaml
dependencies:
  google_generative_ai: ^0.4.0
```

### Step 3: Run the App
```bash
flutter run
```

---

## Usage Examples

### Example Queries & Expected Results

| User Query | AI-Detected Specialty | Reasoning |
|------------|----------------------|-----------|
| "My stomach hurts" | Gastroenterology | Digestive system issue |
| "Heart palpitations" | Cardiology | Heart-related symptom |
| "Skin rash on my arm" | Dermatology | Skin condition |
| "Child has high fever" | Pediatrics | Children's health issue |
| "Severe headache" | Neurology | Brain/nervous system |
| "Knee pain when walking" | Orthopedics | Bone/joint/muscle |
| "Toothache" | Dental | Dental issue |
| "Eye is red and itchy" | Eye Care | Eye problem |
| "Can't stop coughing" | Pulmonology | Lung/breathing issue |
| "Feeling depressed" | Psychiatry | Mental health |
| "Irregular periods" | Gynecology | Women's reproductive |
| "Back pain after workout" | Sports Medicine | Exercise injury |
| "Diabetes management" | Endocrinology | Hormone/metabolic |
| "Frequent urination" | Urology | Urinary system |
| "Joint swelling" | Rheumatology | Joint inflammation |

---

## Technical Implementation

### AI Prompt Engineering

The AI uses this structured prompt:
```
You are a medical triage assistant helping patients find the right doctor specialty.

A user is searching for a doctor with this query: "{user_input}"

Based on these symptoms or keywords, which of the following specialties is the BEST match?
Available specialties: [list of 20+ specialties]

Guidelines:
- Match symptoms to the most appropriate specialty
- For general symptoms (fever, fatigue, checkup) use "General Practice"
- [Specific rules for each specialty category]

If no specialty fits well or the query is unclear, return "General Practice".
Return ONLY the category name from the list above.
```

### Error Handling Strategy

```dart
try {
  // Call AI service
  String? specialty = await aiService.interpretSymptoms(query);
  
  // Validate result
  if (specialty != null && supportedSpecialties.contains(specialty)) {
    return specialty;
  }
  
  // Fallback if AI returns unexpected value
  return "General Practice";
  
} catch (e) {
  // On AI error, return null to trigger traditional search
  print("AI Search Error: $e");
  return null;
}
```

### UI States

1. **Idle State**: Search bar with AI badge visible
2. **Input State**: Dialog with text field for symptoms
3. **Loading State**: CircularProgressIndicator with "AI Analysis..." message
4. **Success State**: Navigate to filtered doctor results
5. **Error State**: SnackBar with fallback suggestion

---

## Customization Options

### Adding New Specialties

Edit `lib/core/ai_search_service.dart`:

```dart
final List<String> supportedSpecialties = [
  // ... existing specialties
  "Your New Specialty",  // Add here
];
```

Then update the AI prompt guidelines to include matching rules for the new specialty.

### Changing AI Model

To use a different Gemini model:

```dart
AISearchService()
    : model = GenerativeModel(
        model: 'gemini-1.5-pro',  // Change model
        apiKey: _apiKey,
      );
```

Available models:
- `gemini-1.5-flash` (default, fast, cost-effective)
- `gemini-1.5-pro` (more accurate, slower)

### Styling the Search Dialog

Modify `_buildSearchBar()` in `patient_home_page.dart`:

```dart
// Change colors
color: const Color(0xFF2563EB).withOpacity(0.1),

// Change icons
child: const Icon(Icons.auto_awesome),

// Change text
const Text('Describe your symptoms...'),
```

---

## Testing the Feature

### Manual Testing Steps

1. **Basic Functionality**
   - Open patient home page
   - Click search bar
   - Type "stomach pain"
   - Click "Analyze"
   - Verify navigates to Gastroenterology specialists

2. **Edge Cases**
   - Test empty query → Should not navigate
   - Test gibberish (asdfgh) → Should fallback to General Practice
   - Test very long query → Should handle gracefully
   - Test special characters → Should not crash

3. **Error Scenarios**
   - Disable internet → Should show error SnackBar
   - Invalid API key → Should show error message
   - API timeout → Should handle with timeout error

4. **UI/UX Tests**
   - Loading indicator appears during analysis
   - Dialog can be cancelled
   - Back button works correctly
   - SnackBar messages display properly

### Automated Testing (Future)

```dart
test('AI interprets stomach pain as Gastroenterology', () async {
  final service = AISearchService();
  final result = await service.interpretSymptoms('stomach pain');
  expect(result, equals('Gastroenterology'));
});
```

---

## Troubleshooting

### Issue: "AI Search Error: Invalid API Key"
**Solution:**
1. Check API key in `ai_search_service.dart`
2. Verify key is from Google AI Studio
3. Ensure API is enabled for your project

### Issue: "AI always returns General Practice"
**Solution:**
1. Check internet connection
2. Verify API quota hasn't been exceeded
3. Review AI prompt - may need more specific guidelines

### Issue: "Loading dialog never closes"
**Solution:**
1. Check for exceptions in console logs
2. Ensure `Navigator.pop(context)` is called in all code paths
3. Verify widget is still mounted before navigation

### Issue: "SnackBar shows error frequently"
**Solution:**
1. Check network connectivity
2. Verify Google Gemini API status
3. Consider increasing timeout duration
4. Implement retry logic

---

## Performance Optimization

### Current Implementation
- **Response Time**: ~1-3 seconds (depends on network)
- **API Calls**: 1 call per search
- **Fallback**: Instant fallback to traditional search

### Optimization Strategies

1. **Caching Recent Searches**
```dart
final Map<String, String> _cache = {};

Future<String?> interpretSymptoms(String query) async {
  // Check cache first
  if (_cache.containsKey(query.toLowerCase())) {
    return _cache[query.toLowerCase()];
  }
  
  // Call AI and cache result
  final result = await _callAI(query);
  _cache[query.toLowerCase()] = result;
  return result;
}
```

2. **Debouncing Rapid Searches**
```dart
Timer? _debounceTimer;

void onSearchChanged(String query) {
  _debounceTimer?.cancel();
  _debounceTimer = Timer(const Duration(milliseconds: 500), () {
    _handleAISearch(query);
  });
}
```

3. **Prefetching Common Queries**
```dart
// Pre-cache common symptom-specialty pairs
final Map<String, String> _commonQueries = {
  'headache': 'Neurology',
  'fever': 'General Practice',
  'chest pain': 'Cardiology',
};
```

---

## Security Considerations

### API Key Management

**Current**: Hardcoded in source file
**Recommended**: Use environment variables

```dart
// Use flutter_dotenv package
import 'package:flutter_dotenv/flutter_dotenv.dart';

static const String _apiKey = String.fromEnvironment('GEMINI_API_KEY');
```

Create `.env` file:
```
GEMINI_API_KEY=your-actual-key-here
```

### Rate Limiting

Google Gemini API has rate limits. Monitor usage:
- Free tier: 60 requests/minute
- Paid tier: Higher limits available

Implement rate limiting in your app:
```dart
int _requestCount = 0;
DateTime? _lastResetTime;

bool _canMakeRequest() {
  final now = DateTime.now();
  if (_lastResetTime == null || 
      now.difference(_lastResetTime!) > const Duration(minutes: 1)) {
    _requestCount = 0;
    _lastResetTime = now;
  }
  return _requestCount < 60;
}
```

---

## Future Enhancements

### Planned Features
1. **Voice Input**: Allow patients to speak symptoms
2. **Multi-language Support**: AI supports 100+ languages
3. **Symptom Severity**: Ask follow-up questions about severity
4. **Urgency Detection**: Identify emergency situations
5. **Doctor Availability**: Real-time slot checking
6. **Insurance Filter**: Match with in-network doctors
7. **Location-Based**: Prioritize nearby specialists

### Advanced AI Capabilities
- **Multi-symptom Analysis**: Handle complex cases with multiple symptoms
- **Medical History Integration**: Consider patient's past conditions
- **Medication Interactions**: Check for drug contraindications
- **Preventive Care Suggestions**: Recommend checkups based on age/risk factors

---

## Analytics & Monitoring

### Track These Metrics
- Number of AI searches per day
- Most common symptom queries
- AI accuracy rate (user clicks on results)
- Average response time
- Error rate by type

### Example Tracking Code
```dart
void _trackAISearch(String query, String? detectedSpecialty, bool success) {
  // Send to analytics service
  Analytics.logEvent('ai_search', parameters: {
    'query': query,
    'specialty': detectedSpecialty,
    'success': success,
    'timestamp': DateTime.now().toIso8601String(),
  });
}
```

---

## Conclusion

The AI-powered symptom search transforms how patients find doctors by:
- ✅ Reducing search friction
- ✅ Eliminating need for medical terminology knowledge
- ✅ Improving doctor-patient matching
- ✅ Enhancing user experience with modern AI

For support or questions, refer to the Health Connect documentation or contact the development team.

---

**Last Updated**: March 23, 2026  
**Version**: 1.0.0  
**Author**: Health Connect Development Team
