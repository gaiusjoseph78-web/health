// import 'package:google_generative_ai/google_generative_ai.dart';

// /// AI-powered medical search service that interprets symptoms and maps them to medical specialties.
// /// 
// /// This service uses Google's Gemini AI to understand natural language queries like
// /// "my stomach hurts" and map them to appropriate medical specialties like "Gastroenterology".
// class AISearchService {
//   // IMPORTANT: Replace with your actual API key from Google AI Studio
//   // Get your key at: https://makersuite.google.com/app/apikey
//   static const String _apiKey = 'YOUR_GEMINI_API_KEY';

//   final GenerativeModel model;

//   // List of specialties supported by Health Connect app
//   final List<String> supportedSpecialties = [
//     "General Practice",
//     "Cardiology",
//     "Dermatology", 
//     "Gastroenterology",
//     "Pediatrics",
//     "Neurology",
//     "Orthopedics",
//     "Dental",
//     "Eye Care",
//     "ENT",
//     "Psychiatry",
//     "Gynecology",
//     "Urology",
//     "Endocrinology",
//     "Rheumatology",
//     "Nephrology",
//     "Oncology",
//     "Pulmonology",
//     "Hematology",
//     "Allergy & Immunology",
//     "Infectious Disease",
//     "Sports Medicine",
//     "Physical Therapy",
//   ];

//   AISearchService()
//       : model = GenerativeModel(
//           model: 'gemini-1.5-flash',
//           apiKey: _apiKey,
//         );

//   /// Interprets user symptoms or natural language queries and returns the most appropriate medical specialty.
//   /// 
//   /// Examples:
//   /// - "my stomach hurts" -> "Gastroenterology"
//   /// - "heart palpitations" -> "Cardiology"
//   /// - "skin rash on arm" -> "Dermatology"
//   /// - "child has fever" -> "Pediatrics"
//   /// 
//   /// Returns null if AI fails to interpret or no matching specialty is found.
//   Future<String?> interpretSymptoms(String query) async {
//     final prompt = """
// You are a medical triage assistant helping patients find the right doctor specialty.

// A user is searching for a doctor with this query: "$query"

// Based on these symptoms or keywords, which of the following specialties is the BEST match?
// Available specialties: ${supportedSpecialties.join(", ")}

// Guidelines:
// - Match symptoms to the most appropriate specialty
// - For general symptoms (fever, fatigue, checkup) use "General Practice"
// - For children's issues, prefer "Pediatrics"
// - For skin issues, use "Dermatology"
// - For bone/joint/muscle issues, use "Orthopedics" or "Physical Therapy"
// - For heart/chest pain, use "Cardiology"
// - For stomach/digestive issues, use "Gastroenterology"
// - For eye problems, use "Eye Care"
// - For mental health concerns, use "Psychiatry"
// - For women's reproductive health, use "Gynecology"
// - For brain/neurological issues, use "Neurology"
// - For ear/nose/throat issues, use "ENT"
// - For diabetes/hormone issues, use "Endocrinology"
// - For kidney issues, use "Nephrology"
// - For lung/breathing issues, use "Pulmonology"
// - For cancer-related concerns, use "Oncology"
// - For blood disorders, use "Hematology"
// - For allergies/immune issues, use "Allergy & Immunology"
// - For sports/exercise injuries, use "Sports Medicine"
// - For urinary/reproductive male issues, use "Urology"
// - For joint inflammation/autoimmune, use "Rheumatology"
// - For infections, use "Infectious Disease"
// - For dental/tooth issues, use "Dental"

// If no specialty fits well or the query is unclear, return "General Practice".
// Return ONLY the category name from the list above. Do not include any explanation or additional text.
// """;

//     try {
//       final content = [Content.text(prompt)];
//       final response = await model.generateContent(content);
//       final result = response.text?.trim();
      
//       print('AI Search - Query: "$query"');
//       print('AI Search - Detected Specialty: "$result"');
      
//       // Validate that the result is in our supported list
//       if (result != null && supportedSpecialties.contains(result)) {
//         return result;
//       }
      
//       // Fallback to General Practice if AI returns something unexpected
//       print('AI Search - AI returned unexpected specialty, falling back to General Practice');
//       return "General Practice";
//     } catch (e) {
//       print("AI Search Error: $e");
//       // On error, return null to fallback to traditional search
//       return null;
//     }
//   }

//   /// Validates if a given specialty is supported by the app.
//   bool isSupportedSpecialty(String specialty) {
//     return supportedSpecialties.contains(specialty);
//   }

//   /// Gets all supported specialties for display purposes.
//   List<String> getSupportedSpecialties() {
//     return List.from(supportedSpecialties);
//   }
// }
