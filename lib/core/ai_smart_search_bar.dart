// import 'package:flutter/material.dart';
// import 'package:speech_to_text/speech_to_text.dart' as stt;
// import 'package:avatar_glow/avatar_glow.dart';
// import 'package:google_generative_ai/google_generative_ai.dart';

// /// All-in-One AI Smart Search Bar with Voice Input
// /// 
// /// Features:
// /// - Type to search with AI symptom interpretation
// /// - Voice-to-text with Google Assistant-style glow animation
// /// - Automatic AI analysis after voice input completes
// /// - Unified search experience (text or voice)
// class AISmartSearchBar extends StatefulWidget {
//   final Function(String query, String? specialty) onSearchComplete;

//   const AISmartSearchBar({super.key, required this.onSearchComplete});

//   @override
//   State<AISmartSearchBar> createState() => _AISmartSearchBarState();
// }

// class _AISmartSearchBarState extends State<AISmartSearchBar> {
//   final TextEditingController _controller = TextEditingController();
//   final stt.SpeechToText _speech = stt.SpeechToText();
//   bool _isListening = false;
//   bool _isAnalyzing = false;

//   // AI Setup - Replace with your actual API key
//   // Get from: https://makersuite.google.com/app/apikey
//   static const String _apiKey = 'YOUR_GEMINI_API_KEY';
  
//   final GenerativeModel model = GenerativeModel(
//     model: 'gemini-1.5-flash',
//     apiKey: _apiKey,
//   );

//   // List of supported medical specialties
//   final List<String> supportedSpecialties = [
//     "General Practice", "Cardiology", "Dermatology", "Gastroenterology",
//     "Pediatrics", "Neurology", "Orthopedics", "Dental", "Eye Care",
//     "ENT", "Psychiatry", "Gynecology", "Urology", "Endocrinology",
//     "Rheumatology", "Nephrology", "Oncology", "Pulmonology",
//     "Hematology", "Allergy & Immunology", "Infectious Disease",
//     "Sports Medicine", "Physical Therapy",
//   ];

//   @override
//   void dispose() {
//     _controller.dispose();
//     _speech.stop();
//     super.dispose();
//   }

//   /// Start/Stop voice listening
//   Future<void> _listen() async {
//     if (!_isListening) {
//       try {
//         // Check if speech recognition is available on this device
//         bool available = await _speech.initialize(
//           onError: (error) {
//             print('Speech recognition error: $error');
//             _showError('Speech recognition not available on this device');
//           },
//           onStatus: (status) {
//             print('Speech status: $status');
//             if (status == 'done' || status == 'notListening') {
//               setState(() => _isListening = false);
//             }
//           },
//         );
        
//         if (!available) {
//           _showError('Speech recognition is not available on this device. Please try typing instead.');
//           return;
//         }
        
//         setState(() => _isListening = true);
        
//         // Start listening with continuous mode enabled
//         _speech.listen(
//           onResult: (val) {
//             setState(() {
//               _controller.text = val.recognizedWords;
              
//               // When we have final result, process with AI
//               if (val.finalResult) {
//                 setState(() => _isListening = false);
//                 _processWithAI(val.recognizedWords);
//               }
//             });
//           },
//           listenFor: const Duration(seconds: 30), // Max listening duration
//           pauseFor: const Duration(seconds: 3),   // Pause before auto-stop
//           partialResults: true,                   // Show real-time transcription
//           onSoundLevelChange: (level) {
//             // Optional: Visual feedback for sound level
//           },
//           cancelOnError: true,
//           listenMode: stt.ListenMode.confirmation,
//         );
//       } catch (e) {
//         print('Speech initialization failed: $e');
//         _showError('Voice search is not available. Please type your symptoms instead.');
//         setState(() => _isListening = false);
//       }
//     } else {
//       // Stop listening
//       setState(() => _isListening = false);
//       _speech.stop();
//     }
//   }

//   /// Process user input with Gemini AI to detect medical specialty
//   Future<void> _processWithAI(String text) async {
//     if (text.isEmpty) return;
    
//     setState(() => _isAnalyzing = true);

//     final prompt = """
// You are a medical triage assistant. A user is searching for a doctor with this query: "$text"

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
//       final specialty = response.text?.trim();
      
//       print('AI Search - Query: "$text"');
//       print('AI Search - Detected Specialty: "$specialty"');
      
//       // Validate and notify
//       widget.onSearchComplete(text, specialty);
//     } catch (e) {
//       print('AI Processing Error: $e');
//       // Fallback to General Practice on error
//       widget.onSearchComplete(text, "General Practice");
      
//       if (mounted) {
//         _showError('AI analysis failed. Showing general results.');
//       }
//     } finally {
//       if (mounted) {
//         setState(() => _isAnalyzing = false);
//       }
//     }
//   }

//   /// Handle manual text submission (Enter key)
//   void _onSubmitted(String query) {
//     if (query.isNotEmpty && !_isAnalyzing) {
//       _processWithAI(query);
//     }
//   }

//   /// Show error message
//   void _showError(String message) {
//     if (!mounted) return;
    
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Row(
//           children: [
//             const Icon(Icons.error_outline, color: Colors.white),
//             const SizedBox(width: 12),
//             Expanded(
//               child: Text(
//                 message,
//                 style: const TextStyle(fontSize: 14),
//               ),
//             ),
//           ],
//         ),
//         backgroundColor: Colors.red,
//         duration: const Duration(seconds: 3),
//         behavior: SnackBarBehavior.floating,
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
//         margin: const EdgeInsets.all(16),
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(30),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withOpacity(0.12),
//             blurRadius: 10,
//             offset: const Offset(0, 4),
//           ),
//         ],
//       ),
//       child: Row(
//         children: [
//           // Search Icon
//           const Icon(
//             Icons.search,
//             color: Color(0xFF2563EB),
//             size: 24,
//           ),
          
//           const SizedBox(width: 12),
          
//           // Text Input Field
//           Expanded(
//             child: TextField(
//               controller: _controller,
//               onSubmitted: _onSubmitted,
//               decoration: InputDecoration(
//                 hintText: "Search symptoms or doctors...",
//                 hintStyle: TextStyle(
//                   color: Colors.grey.shade600,
//                   fontSize: 15,
//                 ),
//                 border: InputBorder.none,
//                 contentPadding: const EdgeInsets.symmetric(vertical: 8),
//               ),
//               style: const TextStyle(
//                 fontSize: 15,
//                 color: Color(0xFF1E293B),
//               ),
//             ),
//           ),
          
//           // Loading Indicator (when analyzing)
//           if (_isAnalyzing) ...[
//             const SizedBox(width: 8),
//             SizedBox(
//               width: 20,
//               height: 20,
//               child: CircularProgressIndicator(
//                 strokeWidth: 2,
//                 color: const Color(0xFF2563EB),
//               ),
//             ),
//             const SizedBox(width: 8),
//           ],
          
//           // Voice Input Button with Glow Animation
//           AvatarGlow(
//             animate: _isListening,
//             glowColor: _isListening ? Colors.red : const Color(0xFF2563EB),
//             duration: const Duration(milliseconds: 2000),
//             repeat: true,
//             child: Material(
//               color: Colors.transparent,
//               child: InkWell(
//                 onTap: _isAnalyzing ? null : _listen,
//                 borderRadius: BorderRadius.circular(24),
//                 child: Padding(
//                   padding: const EdgeInsets.all(8),
//                   child: Icon(
//                     _isListening ? Icons.mic : Icons.mic_none,
//                     color: _isListening ? Colors.red : Colors.grey.shade600,
//                     size: 24,
//                   ),
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
