import 'dart:convert';

import 'package:shopple/models/ai_agent/agent_intents.dart';
import 'package:shopple/services/ai/gemini_service.dart';
import 'package:shopple/services/ai/pii_sanitizer.dart';
import 'package:shopple/config/feature_flags_ai.dart';

/// Abstraction for parsing a free-form user command into a structured command.
abstract class AgentParsingProvider {
  Future<AgentParsedCommand?> parse(
    String input, {
    void Function(String token)? onStream,
  });
  String get id;
}

/// Heuristic / rule based fallback parser (always available).
class HeuristicParsingProvider implements AgentParsingProvider {
  @override
  String get id => 'heuristic';

  @override
  Future<AgentParsedCommand?> parse(
    String input, {
    void Function(String token)? onStream,
  }) async {
    return AgentCommandParser.parse(input);
  }
}

/// Gemini LLM JSON parser provider (gated by feature flag). Supports optional token streaming.
class GeminiLLMParsingProvider implements AgentParsingProvider {
  @override
  String get id => 'gemini_llm';

  @override
  Future<AgentParsedCommand?> parse(
    String input, {
    void Function(String token)? onStream,
  }) async {
    if (!AIFeatureFlags.llmParsingEnabled) return null;
    final sanitized = PIISanitizer.redact(input);
    final prompt = _buildParsingPrompt(sanitized);

    try {
      // If streaming enabled, consume stream and progressively try to parse JSON.
      if (AIFeatureFlags.streamingUIEnabled && onStream != null) {
        final buffer = StringBuffer();
        await for (final token in GeminiService.instance.generateTextStream(
          prompt,
        )) {
          if (token.isEmpty) continue;
          buffer.write(token);
          onStream(token);
          final parsed = _attemptJson(buffer.toString());
          if (parsed != null) {
            return parsed; // Early resolution when JSON complete.
          }
        }
        // Stream ended – final attempt.
        return _attemptJson(buffer.toString());
      }
      // Non-streaming path.
      final raw = await GeminiService.instance.generateText(prompt);
      return _attemptJson(raw);
    } catch (_) {
      return null; // swallow errors – caller will fallback.
    }
  }

  AgentParsedCommand? _attemptJson(String raw) {
    final jsonText = _extractJsonObject(raw);
    if (jsonText == null) return null;
    try {
      final decoded = json.decode(jsonText);
      if (decoded is! Map) return null;
      final listName = (decoded['listName'] as String?)?.trim();
      final create =
          decoded['createList'] == true &&
          listName != null &&
          listName.isNotEmpty;
      // Intent classification from LLM
      final intent = (decoded['intent'] as String?)?.trim();
      final queryProductPhrase = (decoded['queryProductPhrase'] as String?)?.trim();
      final itemsRaw = decoded['items'];
      final List<String> items = itemsRaw is List
          ? itemsRaw
                .whereType<String>()
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList()
          : <String>[];
      if (listName == null && items.isEmpty && intent == null) return null;
      // Attempt budget & date fields if LLM returns them (future-proof), else null
      double? budget;
      if (decoded['budget'] is num) {
        budget = (decoded['budget'] as num).toDouble();
      }
      DateTime? startDate;
      DateTime? endDate;
      if (decoded['startDate'] is String) {
        startDate = DateTime.tryParse(decoded['startDate']);
      }
      if (decoded['endDate'] is String) {
        endDate = DateTime.tryParse(decoded['endDate']);
      }
      // Optional quantities map: support future schema field "itemQuantities" map phrase->int
      Map<String, int> itemQuantities = {};
      if (decoded['itemQuantities'] is Map) {
        (decoded['itemQuantities'] as Map).forEach((k, v) {
          final key = k.toString();
          if (v is num) {
            final vi = v.toInt();
            if (vi > 0) itemQuantities[key] = vi;
          }
        });
      }
      return AgentParsedCommand(
        listName: listName,
        rawItemPhrases: items,
        createListRequested: create,
        budgetLimit: budget,
        startDate: startDate,
        endDate: endDate,
        itemQuantities: itemQuantities,
        intent: intent,
        queryProductPhrase: queryProductPhrase,
      );
    } catch (_) {
      return null;
    }
  }

  String _buildParsingPrompt(String userInput) {
    return 'You are a strict JSON producing parser for a shopping list assistant.\n'
        'Extract from USER INPUT: the intent, optional list name, whether a list should be created, item phrases, OPTIONAL budget limit (number), OPTIONAL date range (start & end).\n'
        'Rules:\n'
        '- Return ONLY a JSON object, no markdown, no commentary.\n'
        '- JSON schema: {"intent": String, "queryProductPhrase": String|null, "listName": String|null, "createList": Boolean, "items": [String], "budget": Number|null, "startDate": String|null, "endDate": String|null, "itemQuantities": {String: Number}|null }\n'
        '- intent: classify the primary intent. MUST be one of these exact values:\n'
        '  * "create_list" - user wants to create a new shopping list\n'
        '  * "add_items" - user wants to add products to a list (default for plain product names like "milk, eggs")\n'
        '  * "price_query" - user asks about the price/cost of a product\n'
        '  * "availability_check" - user asks if/where a product is available, which stores have it\n'
        '  * "compare_prices" - user wants to compare prices across stores\n'
        '  * "remove_item" - user wants to remove/delete an item from a list\n'
        '  * "list_item_count" - user asks how many items are in a list\n'
        '  * "show_list_items" - user asks what items are in a list\n'
        '  * "product_list_count" - user asks in how many lists a product appears\n'
        '  * "general" - none of the above / general question\n'
        '- queryProductPhrase: for query intents (price_query, availability_check, compare_prices, remove_item, product_list_count), extract the product/item name being queried. null for non-query intents.\n'
        '- listName: name of list if user asks to create or references one (e.g. "create a new list called dinner" -> "Dinner"). Capitalize first letter.\n'
        '- createList: true only if user explicitly requests creation (words like create/make/new list/start a list).\n'
        '- items: individual product phrases to attempt to add. Split on commas + conjunctions. Remove filler words. For query intents, leave empty.\n'
        '- itemQuantities: map each original item phrase to an integer quantity ONLY when user clearly specifies a number or words like "a dozen" (12). Omit when unspecified.\n'
        '- budget: numeric value if user sets a budget / limit / cap. null otherwise.\n'
        '- Date range: detect phrases like "from 5/9 to 7/9", "next week". ISO YYYY-MM-DD.\n'
        '- If brand specific item like "coca cola" include as is.\n'
        '- If user references an existing list without create verbs, listName may appear but createList should be false.\n'
        'USER INPUT: $userInput\nReturn JSON now.';
  }

  String? _extractJsonObject(String text) {
    final start = text.indexOf('{');
    if (start == -1) return null;
    int depth = 0;
    for (int i = start; i < text.length; i++) {
      final c = text[i];
      if (c == '{') {
        depth++;
      } else if (c == '}') {
        depth--;
        if (depth == 0) return text.substring(start, i + 1);
      }
    }
    return null;
  }
}
