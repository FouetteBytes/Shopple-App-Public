import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shopple/controllers/ai_agent_controller.dart';
import 'package:shopple/models/ai_agent/agent_intents.dart';
import 'package:shopple/widgets/common/liquid_glass.dart';
import 'package:shopple/widgets/common/liquid_glass_button.dart';
import 'package:shopple/widgets/common/liquid_text_field.dart';

class AIListAssistantSheet extends StatefulWidget {
  final String? prefill;
  final String? listId;
  final String? listName;
  const AIListAssistantSheet({super.key, this.prefill, this.listId, this.listName});
  @override
  State<AIListAssistantSheet> createState() => _AIListAssistantSheetState();
}

class _AIListAssistantSheetState extends State<AIListAssistantSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  /// Local conversation messages for chat-like display
  final List<_ChatMessage> _messages = [];

  @override
  void initState() {
    super.initState();
    if (widget.prefill != null) {
      _input.text = widget.prefill!;
    }
    // Add welcome message
    _messages.add(_ChatMessage(
      text: widget.listId != null
          ? 'Hi! I\'m your AI assistant for "${widget.listName}". I can:\n'
            '• Add items — just type item names\n'
            '• Remove items from this list\n'
            '• Check product prices\n'
            '• Check store availability\n'
            '• Compare prices across stores\n\n'
            'Try: "milk, eggs, bread" or "what\'s the price of coca cola?"'
          : 'Hi! I can help you with products, prices, and shopping lists!',
      isUser: false,
      type: _MsgType.info,
    ));
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Detect whether user input is obviously a conversational query vs add-item shorthand.
  /// This is a fast local heuristic used only as a safety net; the LLM classifies intent properly.
  bool _isQueryIntent(String text) {
    final lower = text.toLowerCase().trim();
    if (lower.contains('?')) return true;
    if (lower.split(' ').length >= 4) return true; // sentences are likely queries
    if (RegExp(r"^(what|how|where|which|is|does|do|can|show|compare|check|find|tell|remove|delete)[\s']").hasMatch(lower)) return true;
    if (RegExp(r'(price|cost|available|availability|store|supermarket|compare|cheapest|expensive)\b').hasMatch(lower)) return true;
    return false;
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleSend() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();

    // Add user message to chat
    setState(() {
      _messages.add(_ChatMessage(text: text, isUser: true));
    });
    _scrollToBottom();

    final agent = Get.find<AIAgentController>();

    // Smart command routing: only prefix "add" for plain item names, not queries
    String command = text;
    if (widget.listId != null && !_isQueryIntent(text) && !text.toLowerCase().startsWith('add ')) {
      command = 'add $text';
    }

    // Run the agent command (single-shot so we get full results)
    await agent.runUserCommand(command, targetListId: widget.listId, stepByStep: false);

    // Collect agent logs as assistant response messages
    if (!mounted) return;
    final logs = agent.logs;
    final queryResults = logs.where((l) => l.type == 'query_result').toList();
    final addResults = logs.where((l) =>
        l.type.startsWith('add') ||
        l.type == 'completion_success' ||
        l.type == 'completion_partial').toList();
    final removeResults = logs.where((l) => l.type == 'remove_item').toList();
    final pendingRemovals = logs.where((l) => l.type == 'pending_removal').toList();
    final pendingAdds = logs.where((l) => l.type == 'pending_add').toList();
    final errors = logs.where((l) => !l.success).toList();
    final shown = <AgentActionLog>{};

    setState(() {
      for (final log in queryResults) {
        final prods = log.meta?['products'] as List<dynamic>?;
        _messages.add(_ChatMessage(
          text: log.description,
          isUser: false,
          type: _MsgType.info,
          imageUrl: log.meta?['imageUrl'] as String?,
          productName: log.meta?['productName'] as String?,
          products: prods?.map((p) => Map<String, dynamic>.from(p as Map)).toList(),
        ));
        shown.add(log);
      }
      for (final log in pendingRemovals) {
        final candidates = log.meta?['candidates'] as List<dynamic>?;
        final listId = log.meta?['listId'] as String?;
        _messages.add(_ChatMessage(
          text: log.description,
          isUser: false,
          type: _MsgType.info,
          removalCandidates: candidates?.map((c) => Map<String, dynamic>.from(c as Map)).toList(),
          removalListId: listId,
        ));
        shown.add(log);
      }
      for (final log in pendingAdds) {
        final candidates = log.meta?['candidates'] as List<dynamic>?;
        final listId = log.meta?['listId'] as String?;
        final quantity = log.meta?['quantity'] as int? ?? 1;
        _messages.add(_ChatMessage(
          text: log.description,
          isUser: false,
          type: _MsgType.info,
          addCandidates: candidates?.map((c) => Map<String, dynamic>.from(c as Map)).toList(),
          addListId: listId,
          addQuantity: quantity,
        ));
        shown.add(log);
      }
      for (final log in removeResults) {
        _messages.add(_ChatMessage(
          text: log.description,
          isUser: false,
          type: log.success ? _MsgType.success : _MsgType.error,
        ));
        shown.add(log);
      }
      for (final log in addResults) {
        _messages.add(_ChatMessage(
          text: log.description,
          isUser: false,
          type: log.success ? _MsgType.success : _MsgType.error,
          imageUrl: log.meta?['imageUrl'] as String?,
          productName: log.meta?['productName'] as String?,
        ));
        shown.add(log);
      }
      for (final log in errors) {
        if (!shown.contains(log)) {
          _messages.add(_ChatMessage(text: log.description, isUser: false, type: _MsgType.error));
          shown.add(log);
        }
      }
      // Fallback: if nothing meaningful was shown, summarize other logs
      if (shown.isEmpty) {
        final extra = logs.where((l) =>
            l.type != 'parse' && l.type != 'parse_provider' &&
            l.type != 'plan' && l.type != 'plan_steps' &&
            l.type != 'parse_steps' && l.type != 'parse_step' &&
            l.type != 'plan_step' && l.type != 'execute_step' &&
            l.type != 'finalize' && l.type != 'search_observe' &&
            l.type != 'completion_empty').toList();
        if (extra.isNotEmpty) {
          for (final log in extra) {
            _messages.add(_ChatMessage(
              text: log.description,
              isUser: false,
              type: log.success ? _MsgType.normal : _MsgType.error,
            ));
          }
        } else {
          _messages.add(_ChatMessage(
            text: 'Done! Let me know if you need anything else.',
            isUser: false,
          ));
        }
      }
    });
    _scrollToBottom();
  }

  /// Add a product from the AI results to the current shopping list
  Future<void> _addProductToList(String productId, String productName) async {
    if (widget.listId == null) return;
    final agent = Get.find<AIAgentController>();
    // Directly add via confirmAddItem since the user already picked a specific product from the results.
    await agent.confirmAddItem(widget.listId!, productId, productName, 1);

    if (!mounted) return;
    final addResults = agent.logs.where((l) => l.type == 'add_item').toList();

    setState(() {
      if (addResults.isNotEmpty) {
        final log = addResults.last;
        _messages.add(_ChatMessage(
          text: log.description,
          isUser: false,
          type: log.success ? _MsgType.success : _MsgType.error,
          imageUrl: log.meta?['imageUrl'] as String?,
          productName: log.meta?['productName'] as String?,
        ));
      } else {
        _messages.add(_ChatMessage(text: '\u2705 Added "$productName" to your list', isUser: false, type: _MsgType.success));
      }
    });
    _scrollToBottom();
  }

  /// Confirm removal of a specific item after user selects from candidates
  Future<void> _confirmAndRemoveItem(String listId, String itemId, String itemName) async {
    final agent = Get.find<AIAgentController>();
    await agent.confirmRemoveItem(listId, itemId, itemName);

    if (!mounted) return;
    final removeResults = agent.logs.where((l) => l.type == 'remove_item').toList();
    setState(() {
      if (removeResults.isNotEmpty) {
        final log = removeResults.last;
        _messages.add(_ChatMessage(
          text: log.description,
          isUser: false,
          type: log.success ? _MsgType.success : _MsgType.error,
        ));
      } else {
        _messages.add(_ChatMessage(
          text: '\u2705 Removed "$itemName" from the list',
          isUser: false,
          type: _MsgType.success,
        ));
      }
    });
    _scrollToBottom();
  }

  /// Confirm adding a product after user selects from candidates
  Future<void> _confirmAndAddItem(String listId, String productId, String productName, int quantity) async {
    final agent = Get.find<AIAgentController>();
    await agent.confirmAddItem(listId, productId, productName, quantity);

    if (!mounted) return;
    final addResults = agent.logs.where((l) => l.type == 'add_item').toList();
    setState(() {
      if (addResults.isNotEmpty) {
        final log = addResults.last;
        _messages.add(_ChatMessage(
          text: log.description,
          isUser: false,
          type: log.success ? _MsgType.success : _MsgType.error,
          imageUrl: log.meta?['imageUrl'] as String?,
          productName: log.meta?['productName'] as String?,
        ));
      } else {
        _messages.add(_ChatMessage(
          text: '\u2705 Added "$productName" to your list',
          isUser: false,
          type: _MsgType.success,
        ));
      }
    });
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<AIAgentController>(
      builder: (agent) {
        return Column(
          children: [
            // List context banner
            if (widget.listId != null && widget.listName != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LiquidGlass(
                  borderRadius: 12,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  gradientColors: [
                    Colors.greenAccent.withValues(alpha: .10),
                    Colors.white.withValues(alpha: .04),
                  ],
                  borderColor: Colors.greenAccent.withValues(alpha: .25),
                  child: Row(
                    children: [
                      const Icon(Icons.list_alt, size: 16, color: Colors.greenAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Working with: ${widget.listName}',
                          style: GoogleFonts.inter(
                            color: Colors.greenAccent,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (agent.isRunning)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LinearProgressIndicator(
                  backgroundColor: Colors.transparent,
                  color: Colors.lightGreenAccent,
                  minHeight: 2,
                ),
              ),
            // Chat messages
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                itemCount: _messages.length + (agent.isRunning ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == _messages.length && agent.isRunning) {
                    return _TypingIndicator();
                  }
                  return _ChatBubble(
                    message: _messages[index],
                    onAddProduct: widget.listId != null
                        ? (productId, name) => _addProductToList(productId, name)
                        : null,
                    onConfirmRemove: widget.listId != null
                        ? (listId, itemId, itemName) => _confirmAndRemoveItem(listId, itemId, itemName)
                        : null,
                    onConfirmAdd: widget.listId != null
                        ? (listId, productId, productName, quantity) => _confirmAndAddItem(listId, productId, productName, quantity)
                        : null,
                  );
                },
              ),
            ),
            // Quick action chips (only for list context)
            if (!agent.isRunning && widget.listId != null)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    LiquidGlassButton.text(
                      text: 'Check price',
                      icon: Icons.attach_money,
                      accentColor: Colors.greenAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      fontSize: 12,
                      onTap: () {
                        _input.text = 'price of ';
                        _input.selection = TextSelection.fromPosition(TextPosition(offset: _input.text.length));
                      },
                    ),
                    const SizedBox(width: 6),
                    LiquidGlassButton.text(
                      text: 'Availability',
                      icon: Icons.store,
                      accentColor: Colors.greenAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      fontSize: 12,
                      onTap: () {
                        _input.text = 'is  available?';
                        _input.selection = TextSelection.fromPosition(const TextPosition(offset: 3));
                      },
                    ),
                    const SizedBox(width: 6),
                    LiquidGlassButton.text(
                      text: 'Compare prices',
                      icon: Icons.compare_arrows,
                      accentColor: Colors.greenAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      fontSize: 12,
                      onTap: () {
                        _input.text = 'compare prices of ';
                        _input.selection = TextSelection.fromPosition(TextPosition(offset: _input.text.length));
                      },
                    ),
                    const SizedBox(width: 6),
                    LiquidGlassButton.text(
                      text: 'Remove item',
                      icon: Icons.remove_circle_outline,
                      accentColor: Colors.greenAccent,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      fontSize: 12,
                      onTap: () {
                        _input.text = 'remove ';
                        _input.selection = TextSelection.fromPosition(TextPosition(offset: _input.text.length));
                      },
                    ),
                  ],
                ),
              ),
            _Composer(
              controller: _input,
              hintText: widget.listId != null
                  ? 'Ask anything or add items...'
                  : 'Ask about products, prices...',
              onSend: agent.isRunning ? null : _handleSend,
              onCancel: agent.isRunning ? agent.requestCancel : null,
            ),
          ],
        );
      },
    );
  }
}

// ─── Models ─────────────────────────────────────────────────────────

enum _MsgType { normal, success, info, error }

class _ChatMessage {
  final String text;
  final bool isUser;
  final _MsgType type;
  final String? imageUrl;
  final String? productName;
  final List<Map<String, dynamic>>? products;
  final List<Map<String, dynamic>>? removalCandidates;
  final String? removalListId;
  final List<Map<String, dynamic>>? addCandidates;
  final String? addListId;
  final int addQuantity;
  _ChatMessage({
    required this.text,
    required this.isUser,
    this.type = _MsgType.normal,
    this.imageUrl,
    this.productName,
    this.products,
    this.removalCandidates,
    this.removalListId,
    this.addCandidates,
    this.addListId,
    this.addQuantity = 1,
  });
}

// ─── Widgets ────────────────────────────────────────────────────────

class _ChatBubble extends StatelessWidget {
  final _ChatMessage message;
  final void Function(String productId, String productName)? onAddProduct;
  final void Function(String listId, String itemId, String itemName)? onConfirmRemove;
  final void Function(String listId, String productId, String productName, int quantity)? onConfirmAdd;
  const _ChatBubble({required this.message, this.onAddProduct, this.onConfirmRemove, this.onConfirmAdd});

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final Color accentColor;
    final Color textColor;

    if (isUser) {
      accentColor = Colors.greenAccent;
      textColor = Colors.white;
    } else {
      switch (message.type) {
        case _MsgType.success:
          accentColor = Colors.greenAccent;
          textColor = Colors.white;
        case _MsgType.info:
          accentColor = Colors.blueAccent;
          textColor = Colors.white;
        case _MsgType.error:
          accentColor = Colors.redAccent;
          textColor = Colors.redAccent;
        case _MsgType.normal:
          accentColor = Colors.white;
          textColor = Colors.white;
      }
    }

    // If we have structured product data, show product cards instead of plain text
    if (!isUser && message.products != null && message.products!.isNotEmpty) {
      return _buildProductCards(context, message.products!);
    }

    // If we have removal candidates, show inline confirmation cards
    if (!isUser && message.removalCandidates != null && message.removalCandidates!.isNotEmpty) {
      return _buildRemovalConfirmation(context, message.removalCandidates!, message.removalListId ?? '');
    }

    // If we have add candidates, show inline add-confirmation cards
    if (!isUser && message.addCandidates != null && message.addCandidates!.isNotEmpty) {
      return _buildAddConfirmation(context, message.addCandidates!, message.addListId ?? '', message.addQuantity);
    }

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: LiquidGlass(
          borderRadius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          gradientColors: isUser
              ? [accentColor.withValues(alpha: .15), accentColor.withValues(alpha: .08)]
              : [accentColor.withValues(alpha: .12), Colors.white.withValues(alpha: .04)],
          borderColor: accentColor.withValues(alpha: isUser ? .35 : .25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!isUser)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_iconForType(message.type), size: 14, color: _colorForType(message.type)),
                      const SizedBox(width: 4),
                      Text('Shopple AI', style: GoogleFonts.inter(
                        color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
            // Product image + name header when available (no product cards)
            if (message.imageUrl != null && message.imageUrl!.isNotEmpty) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                      imageUrl: message.imageUrl!,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white10,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.shopping_bag_outlined, color: Colors.white38, size: 20),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        width: 44, height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white10,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.shopping_bag_outlined, color: Colors.white38, size: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (message.productName != null)
                    Expanded(
                      child: Text(
                        message.productName!,
                        style: GoogleFonts.inter(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            Text(
              message.text,
              style: GoogleFonts.inter(color: textColor, fontSize: 13.5, height: 1.4),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildProductCards(BuildContext context, List<Map<String, dynamic>> products) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_awesome, size: 14, color: Colors.greenAccent),
                  const SizedBox(width: 4),
                  Text('Shopple AI · ${products.length} product${products.length > 1 ? "s" : ""} found',
                    style: GoogleFonts.inter(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            ...products.map((p) {
              final productId = p['id'] as String? ?? '';
              final name = p['name'] as String? ?? '';
              final imageUrl = p['imageUrl'] as String? ?? '';
              final size = p['size'] as String? ?? '';
              final brand = p['brand'] as String? ?? '';
              final prices = (p['prices'] as List<dynamic>?) ?? [];

              double? bestPrice;
              for (final pr in prices) {
                final m = pr as Map<String, dynamic>;
                final price = (m['price'] as num?)?.toDouble();
                if (price != null && (bestPrice == null || price < bestPrice)) bestPrice = price;
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: LiquidGlass(
                  borderRadius: 14,
                  padding: const EdgeInsets.all(10),
                  gradientColors: [
                    Colors.greenAccent.withValues(alpha: .08),
                    Colors.white.withValues(alpha: .03),
                  ],
                  borderColor: Colors.greenAccent.withValues(alpha: .20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: imageUrl.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: imageUrl,
                                width: 52, height: 52,
                                fit: BoxFit.cover,
                                placeholder: (_, __) => Container(width: 52, height: 52, color: Colors.white10,
                                  child: const Icon(Icons.shopping_bag_outlined, color: Colors.white24, size: 24)),
                                errorWidget: (_, __, ___) => Container(width: 52, height: 52, color: Colors.white10,
                                  child: const Icon(Icons.shopping_bag_outlined, color: Colors.white24, size: 24)),
                              )
                            : Container(width: 52, height: 52,
                                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10)),
                                child: const Icon(Icons.shopping_bag_outlined, color: Colors.white24, size: 24)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(name, style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                    maxLines: 2, overflow: TextOverflow.ellipsis),
                                ),
                                if (onAddProduct != null && productId.isNotEmpty)
                                  GestureDetector(
                                    onTap: () => onAddProduct!(productId, name),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.greenAccent.withValues(alpha: .2),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.greenAccent.withValues(alpha: .4)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.add_rounded, size: 14, color: Colors.greenAccent),
                                          const SizedBox(width: 2),
                                          Text('Add', style: GoogleFonts.inter(
                                            color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                if (size.isNotEmpty)
                                  Container(
                                    margin: const EdgeInsets.only(right: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(4)),
                                    child: Text(size, style: GoogleFonts.inter(color: Colors.white60, fontSize: 10)),
                                  ),
                                if (brand.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(4)),
                                    child: Text(brand.toUpperCase(), style: GoogleFonts.inter(color: Colors.white54, fontSize: 9, fontWeight: FontWeight.w600)),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ...prices.map<Widget>((pr) {
                              final m = pr as Map<String, dynamic>;
                              final store = m['store'] as String? ?? '';
                              final price = (m['price'] as num?)?.toDouble() ?? 0;
                              final isBest = bestPrice != null && price == bestPrice && prices.length > 1;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 1),
                                child: Row(
                                  children: [
                                    Icon(isBest ? Icons.star_rounded : Icons.store_outlined, size: 12,
                                      color: isBest ? Colors.amber : Colors.white38),
                                    const SizedBox(width: 3),
                                    Text(_storeDisplayName(store), style: GoogleFonts.inter(color: Colors.white54, fontSize: 11)),
                                    const Spacer(),
                                    Text('Rs. ${price.toStringAsFixed(2)}', style: GoogleFonts.inter(
                                      color: isBest ? Colors.greenAccent : Colors.white, fontSize: 12,
                                      fontWeight: isBest ? FontWeight.w700 : FontWeight.w500)),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  static String _storeDisplayName(String id) {
    switch (id.toLowerCase()) {
      case 'keells': return 'Keells Super';
      case 'cargills': return 'Cargills Food City';
      case 'arpico': return 'Arpico Supercenter';
      default: return id;
    }
  }

  /// Inline removal confirmation with candidate item cards
  Widget _buildRemovalConfirmation(BuildContext context, List<Map<String, dynamic>> candidates, String listId) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.delete_sweep_outlined, size: 14, color: Colors.orangeAccent),
                  const SizedBox(width: 4),
                  Text(
                    candidates.length == 1
                        ? 'Shopple AI · Is this the item?'
                        : 'Shopple AI · Which item to remove?',
                    style: GoogleFonts.inter(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            ...candidates.map((item) {
              final id = item['id'] as String? ?? '';
              final name = item['name'] as String? ?? '';
              final quantity = item['quantity'] as int? ?? 1;
              final isChecked = item['isCompleted'] as bool? ?? false;
              final category = item['category'] as String? ?? '';
              final imageUrl = item['imageUrl'] as String? ?? '';

              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: LiquidGlass(
                  borderRadius: 14,
                  padding: const EdgeInsets.all(10),
                  gradientColors: [
                    Colors.orangeAccent.withValues(alpha: .10),
                    Colors.white.withValues(alpha: .04),
                  ],
                  borderColor: Colors.orangeAccent.withValues(alpha: .25),
                  child: Row(
                    children: [
                      // Product image or fallback icon
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: imageUrl.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: imageUrl,
                                width: 44, height: 44,
                                fit: BoxFit.cover,
                                placeholder: (_, __) => Container(width: 44, height: 44, color: Colors.white10,
                                  child: const Icon(Icons.shopping_bag_outlined, color: Colors.white24, size: 20)),
                                errorWidget: (_, __, ___) => Container(width: 44, height: 44, color: Colors.white10,
                                  child: const Icon(Icons.shopping_bag_outlined, color: Colors.white24, size: 20)),
                              )
                            : Container(
                                width: 44, height: 44,
                                decoration: BoxDecoration(
                                  color: Colors.orangeAccent.withValues(alpha: .15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  isChecked ? Icons.check_circle : Icons.shopping_bag_outlined,
                                  color: isChecked ? Colors.greenAccent : Colors.orangeAccent,
                                  size: 20,
                                ),
                              ),
                      ),
                      const SizedBox(width: 10),
                      // Item details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                if (quantity > 1) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: .08),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text('×$quantity', style: GoogleFonts.inter(color: Colors.white60, fontSize: 10)),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                if (category.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: .08),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(category, style: GoogleFonts.inter(color: Colors.white54, fontSize: 10)),
                                  ),
                                if (isChecked) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: Colors.greenAccent.withValues(alpha: .15),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text('checked', style: GoogleFonts.inter(color: Colors.greenAccent, fontSize: 10)),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Remove button
                      if (onConfirmRemove != null)
                        LiquidGlassButton.text(
                          text: 'Remove',
                          icon: Icons.delete_outline,
                          isDestructive: true,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          fontSize: 11,
                          onTap: () => onConfirmRemove!(listId, id, name),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  /// Inline add confirmation with candidate product cards
  Widget _buildAddConfirmation(BuildContext context, List<Map<String, dynamic>> candidates, String listId, int quantity) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.88),
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_shopping_cart, size: 14, color: Colors.greenAccent),
                  const SizedBox(width: 4),
                  Text(
                    candidates.length == 1
                        ? 'Shopple AI \u00b7 Is this what you want to add?'
                        : 'Shopple AI \u00b7 Which product to add?',
                    style: GoogleFonts.inter(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            ...candidates.map((item) {
              final productId = item['productId'] as String? ?? '';
              final name = item['name'] as String? ?? '';
              final imageUrl = item['imageUrl'] as String? ?? '';
              final size = item['size'] as String? ?? '';
              final brand = item['brand'] as String? ?? '';
              final prices = (item['prices'] as List<dynamic>?) ?? [];

              double? bestPrice;
              for (final pr in prices) {
                final m = pr as Map<String, dynamic>;
                final price = (m['price'] as num?)?.toDouble();
                if (price != null && (bestPrice == null || price < bestPrice)) bestPrice = price;
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: LiquidGlass(
                  borderRadius: 14,
                  padding: const EdgeInsets.all(10),
                  gradientColors: [
                    Colors.greenAccent.withValues(alpha: .08),
                    Colors.white.withValues(alpha: .03),
                  ],
                  borderColor: Colors.greenAccent.withValues(alpha: .20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Product image
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: imageUrl.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: imageUrl,
                                width: 52, height: 52,
                                fit: BoxFit.cover,
                                placeholder: (_, __) => Container(width: 52, height: 52, color: Colors.white10,
                                  child: const Icon(Icons.shopping_bag_outlined, color: Colors.white24, size: 24)),
                                errorWidget: (_, __, ___) => Container(width: 52, height: 52, color: Colors.white10,
                                  child: const Icon(Icons.shopping_bag_outlined, color: Colors.white24, size: 24)),
                              )
                            : Container(width: 52, height: 52,
                                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(10)),
                                child: const Icon(Icons.shopping_bag_outlined, color: Colors.white24, size: 24)),
                      ),
                      const SizedBox(width: 10),
                      // Product details + add button
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(name, style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                                    maxLines: 2, overflow: TextOverflow.ellipsis),
                                ),
                                if (onConfirmAdd != null)
                                  GestureDetector(
                                    onTap: () => onConfirmAdd!(listId, productId, name, quantity),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.greenAccent.withValues(alpha: .2),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.greenAccent.withValues(alpha: .4)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.add_rounded, size: 14, color: Colors.greenAccent),
                                          const SizedBox(width: 2),
                                          Text('Add', style: GoogleFonts.inter(
                                            color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                if (size.isNotEmpty)
                                  Container(
                                    margin: const EdgeInsets.only(right: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(4)),
                                    child: Text(size, style: GoogleFonts.inter(color: Colors.white60, fontSize: 10)),
                                  ),
                                if (brand.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .08), borderRadius: BorderRadius.circular(4)),
                                    child: Text(brand.toUpperCase(), style: GoogleFonts.inter(color: Colors.white54, fontSize: 9, fontWeight: FontWeight.w600)),
                                  ),
                                if (quantity > 1)
                                  Container(
                                    margin: const EdgeInsets.only(left: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(color: Colors.greenAccent.withValues(alpha: .12), borderRadius: BorderRadius.circular(4)),
                                    child: Text('\u00d7$quantity', style: GoogleFonts.inter(color: Colors.greenAccent, fontSize: 10, fontWeight: FontWeight.w600)),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ...prices.map<Widget>((pr) {
                              final m = pr as Map<String, dynamic>;
                              final store = m['store'] as String? ?? '';
                              final price = (m['price'] as num?)?.toDouble() ?? 0;
                              final isBest = bestPrice != null && price == bestPrice && prices.length > 1;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 1),
                                child: Row(
                                  children: [
                                    Icon(isBest ? Icons.star_rounded : Icons.store_outlined, size: 12,
                                      color: isBest ? Colors.amber : Colors.white38),
                                    const SizedBox(width: 3),
                                    Text(_storeDisplayName(store), style: GoogleFonts.inter(color: Colors.white54, fontSize: 11)),
                                    const Spacer(),
                                    Text('Rs. ${price.toStringAsFixed(2)}', style: GoogleFonts.inter(
                                      color: isBest ? Colors.greenAccent : Colors.white, fontSize: 12,
                                      fontWeight: isBest ? FontWeight.w700 : FontWeight.w500)),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  IconData _iconForType(_MsgType t) => switch (t) {
    _MsgType.success => Icons.check_circle_outline,
    _MsgType.info    => Icons.info_outline,
    _MsgType.error   => Icons.warning_amber_rounded,
    _MsgType.normal  => Icons.auto_awesome,
  };

  Color _colorForType(_MsgType t) => switch (t) {
    _MsgType.success => Colors.greenAccent,
    _MsgType.info    => Colors.blueAccent,
    _MsgType.error   => Colors.redAccent,
    _MsgType.normal  => Colors.white54,
  };
}

class _TypingIndicator extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: LiquidGlass(
          borderRadius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          gradientColors: [
            Colors.greenAccent.withValues(alpha: .08),
            Colors.white.withValues(alpha: .04),
          ],
          borderColor: Colors.greenAccent.withValues(alpha: .20),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.greenAccent)),
              const SizedBox(width: 8),
              Text('Thinking...', style: GoogleFonts.inter(color: Colors.white54, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback? onSend;
  final VoidCallback? onCancel;
  final String hintText;
  const _Composer({required this.controller, this.onSend, this.onCancel, this.hintText = 'Ask anything...'});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: LiquidTextField(
              controller: controller,
              hintText: hintText,
              minLines: 1,
              maxLines: 4,
              borderRadius: 20,
              accentColor: Colors.greenAccent,
              textInputAction: TextInputAction.send,
              onSubmitted: onSend != null ? (_) => onSend!() : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
          ),
          const SizedBox(width: 8),
          if (onCancel != null)
            LiquidGlassButton.icon(
              onTap: onCancel,
              icon: Icons.stop_circle_outlined,
              iconColor: Colors.orangeAccent,
              accentColor: Colors.orangeAccent,
            ),
          LiquidGlassButton.icon(
            onTap: onSend,
            icon: Icons.send_rounded,
            iconColor: Colors.greenAccent,
            accentColor: Colors.greenAccent,
            size: 40,
            iconSize: 20,
          ),
        ],
      ),
    );
  }
}
