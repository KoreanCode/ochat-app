import 'package:flutter/material.dart';
import '../../../core/design/ochat_design.dart';

/// Keeps an unread anchor stable while older messages are prepended.
class ChatMessageList extends StatefulWidget {
  const ChatMessageList({
    super.key,
    required this.messageIds,
    required this.itemBuilder,
    this.unreadMessageId,
    this.followLatest = false,
    this.onAtLatestChanged,
    this.hasOlder = false,
    this.loadingOlder = false,
    this.onLoadOlder,
  });
  final List<String> messageIds;
  final IndexedWidgetBuilder itemBuilder;
  final String? unreadMessageId;
  final bool followLatest;
  final ValueChanged<bool>? onAtLatestChanged;
  final bool hasOlder;
  final bool loadingOlder;
  final Future<void> Function()? onLoadOlder;

  @override
  State<ChatMessageList> createState() => _ChatMessageListState();
}

class _ChatMessageListState extends State<ChatMessageList>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final _center = GlobalKey();
  bool _showLatest = false;
  bool _requestingOlder = false;
  String? _requestedOldest;

  Future<void> _loadNearTop() async {
    if (!mounted ||
        !_scroll.hasClients ||
        !widget.hasOlder ||
        widget.loadingOlder ||
        _requestingOlder ||
        widget.onLoadOlder == null ||
        widget.messageIds.isEmpty) {
      return;
    }
    final distance = _reverse
        ? _scroll.position.extentAfter
        : _scroll.position.extentBefore;
    if (distance > 160 || _requestedOldest == widget.messageIds.first) return;
    _requestedOldest = widget.messageIds.first;
    _requestingOlder = true;
    try {
      await widget.onLoadOlder!();
    } finally {
      _requestingOlder = false;
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _loadNearTop());
      }
    }
  }

  bool get _reverse => widget.unreadMessageId == null;
  bool get _atLatest =>
      !_scroll.hasClients ||
      (_reverse
              ? _scroll.position.extentBefore
              : _scroll.position.extentAfter) <
          100;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateButton);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateButton());
  }

  @override
  void didUpdateWidget(ChatMessageList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final appended =
        widget.messageIds.isNotEmpty &&
        (oldWidget.messageIds.isEmpty ||
            oldWidget.messageIds.last != widget.messageIds.last);
    if (appended && (_atLatest || widget.followLatest)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goLatest());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateButton());
  }

  @override
  void didChangeMetrics() {
    if (_atLatest) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goLatest());
    }
  }

  void _updateButton() {
    if (!mounted) return;
    if (_scroll.hasClients) {
      widget.onAtLatestChanged?.call(
        (_reverse
                ? _scroll.position.extentBefore
                : _scroll.position.extentAfter) <
            1,
      );
    }
    final show = !_atLatest;
    if (show != _showLatest) setState(() => _showLatest = show);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadNearTop());
  }

  Future<void> _goLatest() async {
    if (!mounted || !_scroll.hasClients) return;
    // Lazy slivers refine their estimated extent as more children are built.
    for (var attempt = 0; attempt < 20; attempt++) {
      if (!mounted || !_scroll.hasClients) return;
      final target = _reverse ? 0.0 : _scroll.position.maxScrollExtent;
      _scroll.jumpTo(target);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_scroll.hasClients) return;
      final remaining = _reverse
          ? _scroll.position.extentBefore
          : _scroll.position.extentAfter;
      if (remaining < 1) break;
    }
    _updateButton();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final found = widget.messageIds.indexOf(widget.unreadMessageId ?? '');
    final anchor = found < 0 ? 0 : found;
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollStartNotification>(
            onNotification: (notification) {
              if (notification.dragDetails != null) {
                _requestedOldest = null;
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _loadNearTop(),
                );
              }
              return false;
            },
            child: _reverse
                ? Align(
                    alignment: Alignment.topCenter,
                    child: ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(
                        vertical: OchatSpace.x3,
                        horizontal: OchatSpace.x4,
                      ),
                      itemCount: widget.messageIds.length,
                      itemBuilder: (context, index) => widget.itemBuilder(
                        context,
                        widget.messageIds.length - 1 - index,
                      ),
                    ),
                  )
                : CustomScrollView(
                    controller: _scroll,
                    center: _center,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: OchatSpace.x4,
                        ),
                        sliver: SliverList.builder(
                          itemCount: anchor,
                          itemBuilder: (context, index) =>
                              widget.itemBuilder(context, anchor - 1 - index),
                        ),
                      ),
                      SliverPadding(
                        key: _center,
                        padding: const EdgeInsets.fromLTRB(
                          OchatSpace.x4,
                          0,
                          OchatSpace.x4,
                          OchatSpace.x3,
                        ),
                        sliver: SliverList.builder(
                          itemCount: widget.messageIds.length - anchor,
                          itemBuilder: (context, index) =>
                              widget.itemBuilder(context, anchor + index),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        if (widget.loadingOlder)
          const Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    semanticsLabel: '이전 메시지 불러오는 중',
                  ),
                ),
              ),
            ),
          ),
        if (_showLatest)
          Positioned(
            right: 16,
            bottom: 12,
            child: FloatingActionButton.small(
              heroTag: null,
              backgroundColor: context.colors.surfaceRaised,
              foregroundColor: context.colors.primaryText,
              tooltip: '최신 메시지로 이동',
              onPressed: _goLatest,
              child: const Icon(Icons.arrow_downward, size: 20),
            ),
          ),
      ],
    );
  }
}
