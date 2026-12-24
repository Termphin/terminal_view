import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:terminal_view/src/core/buffer/cell_offset.dart';
import 'package:terminal_view/src/core/input/keys.dart';
import 'package:terminal_view/src/terminal.dart';
import 'package:terminal_view/src/ui/controller.dart';
import 'package:terminal_view/src/core/cursor_type.dart';
import 'package:terminal_view/src/ui/custom_text_edit.dart';
import 'package:terminal_view/src/ui/gesture/gesture_handler.dart';
import 'package:terminal_view/src/ui/input_map.dart';
import 'package:terminal_view/src/ui/keyboard_listener.dart';
import 'package:terminal_view/src/ui/keyboard_visibility.dart';
import 'package:terminal_view/src/ui/render.dart';
import 'package:terminal_view/src/ui/scroll_handler.dart';
import 'package:terminal_view/src/ui/shortcut/actions.dart';
import 'package:terminal_view/src/ui/shortcut/shortcuts.dart';
import 'package:terminal_view/src/ui/terminal_text_style.dart';
import 'package:terminal_view/src/ui/terminal_theme.dart';
import 'package:terminal_view/src/ui/themes.dart';

class TerminalView extends StatefulWidget {
  const TerminalView(
    this.terminal, {
    super.key,
    this.controller,
    this.theme = TerminalThemes.defaultTheme,
    this.textStyle = const TerminalStyle(),
    this.textScaler,
    this.padding,
    this.scrollController,
    this.autoResize = true,
    this.backgroundOpacity = 1,
    this.focusNode,
    this.autofocus = false,
    this.onTapUp,
    this.onSecondaryTapDown,
    this.onSecondaryTapUp,
    this.onTertiaryTapDown,
    this.onTertiaryTapUp,
    this.mouseCursor = SystemMouseCursors.text,
    this.keyboardType = TextInputType.emailAddress,
    this.keyboardAppearance = Brightness.dark,
    this.cursorType = TerminalCursorType.block,
    this.alwaysShowCursor = false,
    this.blinkInterval,
    this.resizeSettleDelay = Duration.zero,
    this.glyphAtlas = false,
    this.deleteDetection = false,
    this.naturalText = false,
    this.shortcuts,
    this.onKeyEvent,
    this.readOnly = false,
    this.hardwareKeyboardOnly = false,
    this.simulateScroll = true,
    this.forceAppScrollMode = false,
    this.foregroundPainter,
    this.onSelectionDragChanged,
  });

  /// The underlying terminal that this widget renders.
  final Terminal terminal;

  final TerminalController? controller;

  /// The theme to use for this terminal.
  final TerminalTheme theme;

  /// The style to use for painting characters.
  final TerminalStyle textStyle;

  final TextScaler? textScaler;

  /// Padding around the inner [Scrollable] widget.
  final EdgeInsets? padding;

  /// Scroll controller for the inner [Scrollable] widget.
  final ScrollController? scrollController;

  /// Should this widget automatically notify the underlying terminal when its
  /// size changes. [true] by default.
  final bool autoResize;

  /// Opacity of the terminal background. Set to 0 to make the terminal
  /// background transparent.
  final double backgroundOpacity;

  /// An optional focus node to use as the focus node for this widget.
  final FocusNode? focusNode;

  /// True if this widget will be selected as the initial focus when no other
  /// node in its scope is currently focused.
  final bool autofocus;

  /// Callback for when the user taps on the terminal.
  final void Function(TapUpDetails, CellOffset)? onTapUp;

  /// Function called when the user taps on the terminal with a secondary
  /// button.
  final void Function(TapDownDetails, CellOffset)? onSecondaryTapDown;

  /// Function called when the user stops holding down a secondary button.
  final void Function(TapUpDetails, CellOffset)? onSecondaryTapUp;

  /// Function called when the user presses the middle button, unless a
  /// program with mouse reporting on takes the click.
  final void Function(TapDownDetails, CellOffset)? onTertiaryTapDown;

  /// Function called when the user lets go of the middle button.
  final void Function(TapUpDetails, CellOffset)? onTertiaryTapUp;

  /// The mouse cursor for mouse pointers that are hovering over the terminal.
  /// [SystemMouseCursors.text] by default.
  final MouseCursor mouseCursor;

  /// The type of information for which to optimize the text input control.
  /// [TextInputType.emailAddress] by default.
  final TextInputType keyboardType;

  /// The appearance of the keyboard. [Brightness.dark] by default.
  ///
  /// This setting is only honored on iOS devices.
  final Brightness keyboardAppearance;

  /// The type of cursor to use. [TerminalCursorType.block] by default.
  final TerminalCursorType cursorType;

  /// Whether to always show the cursor. This is useful for debugging.
  /// [false] by default.
  final bool alwaysShowCursor;

  /// How fast the cursor blinks, or null to hold it steady. The blink is run
  /// by the render object, so toggling it costs a repaint and nothing else.
  final Duration? blinkInterval;

  /// How long the view has to hold a height before the terminal is resized
  /// to it; zero, the default, resizes at once. Give it a delay where the
  /// height animates - a soft keyboard sliding in - so the terminal is
  /// resized once, to where the height came to rest, and not for every frame
  /// on the way. A change of width always resizes at once.
  final Duration resizeSettleDelay;

  /// Whether printable ASCII is stamped from an image of the font's glyphs
  /// instead of laid out as text, run by run. The same pixels, for less
  /// work per frame; off by default.
  final bool glyphAtlas;

  /// Workaround to detect delete key for platforms and IMEs that does not
  /// emit hardware delete event. Prefered on mobile platforms. [false] by
  /// default.
  final bool deleteDetection;

  /// Whether the on-screen keyboard works as in any text field, with its
  /// suggestions, corrections, swipes and learning - for a program that
  /// takes prose, such as an AI agent. What it corrects in words already
  /// sent reaches the program as the keys that make the same change. False
  /// by default: a shell takes commands, which no dictionary knows.
  ///
  /// It can change while the keyboard is up. Whoever writes to the program
  /// past this view calls [TerminalViewState.forgetTypedText].
  final bool naturalText;

  /// Shortcuts for this terminal. This has higher priority than input handler
  /// of the terminal If not provided, [defaultTerminalShortcuts] will be used.
  final Map<ShortcutActivator, Intent>? shortcuts;

  /// Keyboard event handler of the terminal. This has higher priority than
  /// [shortcuts] and input handler of the terminal.
  final FocusOnKeyEventCallback? onKeyEvent;

  /// True if no input should send to the terminal.
  final bool readOnly;

  /// True if only hardware keyboard events should be used as input. This will
  /// also prevent any on-screen keyboard to be shown.
  final bool hardwareKeyboardOnly;

  /// If true, when the terminal is in alternate buffer (for example running
  /// vim, man, etc), if the application does not declare that it can handle
  /// scrolling, the terminal will simulate scrolling by sending up/down arrow
  /// keys to the application. This is standard behavior for most terminal
  /// emulators. True by default.
  final bool simulateScroll;

  /// Route touch scrolling to the remote application even in the main buffer.
  final bool forceAppScrollMode;

  /// Paints over the text, under the cursor and the selection. A function
  /// that is not `==` the last one repaints the terminal.
  final TerminalForegroundPainter? foregroundPainter;

  /// Called with true when a long press or a mouse drag starts selecting
  /// text, and with false once the pointer lifts. While it is held near the
  /// top or bottom edge the view scrolls and the selection follows.
  final ValueChanged<bool>? onSelectionDragChanged;

  @override
  State<TerminalView> createState() => TerminalViewState();
}

class TerminalViewState extends State<TerminalView> {
  late FocusNode _focusNode;

  late final ShortcutManager _shortcutManager;

  final _customTextEditKey = GlobalKey<CustomTextEditState>();

  final _scrollableKey = GlobalKey<ScrollableState>();

  final _viewportKey = GlobalKey();

  String? _composingText;

  late TerminalController _controller;

  late ScrollController _scrollController;

  /// True while scroll gestures belong to the application rather than to the
  /// scrollback, which means the scrollback [Scrollable] must not claim the
  /// drag gesture - as the inner one it would always win the gesture arena.
  var _appOwnsScroll = false;

  RenderTerminal get renderTerminal =>
      _viewportKey.currentContext!.findRenderObject() as RenderTerminal;

  @override
  void initState() {
    _focusNode = widget.focusNode ?? FocusNode();
    _controller = widget.controller ?? TerminalController();
    _scrollController = widget.scrollController ?? ScrollController();
    _shortcutManager = ShortcutManager(
      shortcuts: widget.shortcuts ?? defaultTerminalShortcuts,
    );
    _appOwnsScroll = _resolveAppOwnsScroll();
    widget.terminal.addListener(_onScrollOwnerMaybeChanged);
    super.initState();
  }

  bool _resolveAppOwnsScroll() =>
      terminalOwnsScroll(widget.terminal, widget.forceAppScrollMode);

  void _onScrollOwnerMaybeChanged() {
    if (_appOwnsScroll == _resolveAppOwnsScroll()) return;
    setState(() => _appOwnsScroll = _resolveAppOwnsScroll());
  }

  @override
  void didUpdateWidget(TerminalView oldWidget) {
    if (oldWidget.focusNode != widget.focusNode) {
      if (oldWidget.focusNode == null) {
        _focusNode.dispose();
      }
      _focusNode = widget.focusNode ?? FocusNode();
    }
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller == null) {
        _controller.dispose();
      }
      _controller = widget.controller ?? TerminalController();
    }
    if (oldWidget.scrollController != widget.scrollController) {
      if (oldWidget.scrollController == null) {
        _scrollController.dispose();
      }
      _scrollController = widget.scrollController ?? ScrollController();
    }
    if (oldWidget.terminal != widget.terminal) {
      oldWidget.terminal.removeListener(_onScrollOwnerMaybeChanged);
      widget.terminal.addListener(_onScrollOwnerMaybeChanged);
    }
    _appOwnsScroll = _resolveAppOwnsScroll();
    _shortcutManager.shortcuts = widget.shortcuts ?? defaultTerminalShortcuts;
    super.didUpdateWidget(oldWidget);
  }

  @override
  void dispose() {
    _returnEchoTimer?.cancel();
    widget.terminal.removeListener(_onScrollOwnerMaybeChanged);
    if (widget.focusNode == null) {
      _focusNode.dispose();
    }
    if (widget.controller == null) {
      _controller.dispose();
    }
    if (widget.scrollController == null) {
      _scrollController.dispose();
    }
    _shortcutManager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget child = Scrollable(
      key: _scrollableKey,
      controller: _scrollController,
      // While the application owns scrolling, the scrollback must not enter
      // the gesture arena: as the inner Scrollable it would always win the
      // drag and the alternate buffer would never see the scroll.
      physics: _appOwnsScroll ? const NeverScrollableScrollPhysics() : null,
      viewportBuilder: (context, offset) {
        return _TerminalView(
          key: _viewportKey,
          terminal: widget.terminal,
          controller: _controller,
          offset: offset,
          padding: EdgeInsets.zero,
          autoResize: widget.autoResize,
          textStyle: widget.textStyle,
          textScaler: widget.textScaler ?? MediaQuery.textScalerOf(context),
          theme: widget.theme,
          focusNode: _focusNode,
          cursorType: widget.cursorType,
          alwaysShowCursor: widget.alwaysShowCursor,
          blinkInterval: widget.blinkInterval,
          resizeSettleDelay: widget.resizeSettleDelay,
          glyphAtlas: widget.glyphAtlas,
          devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
          onEditableRect: _onEditableRect,
          composingText: _composingText,
          foregroundPainter: widget.foregroundPainter,
        );
      },
    );

    child = TerminalScrollGestureHandler(
      terminal: widget.terminal,
      simulateScroll: widget.simulateScroll,
      forceAppScrollMode: widget.forceAppScrollMode,
      getCellOffset: (offset) => renderTerminal.getViewportCellOffset(offset),
      getLineHeight: () => renderTerminal.lineHeight,
      child: child,
    );

    if (!widget.hardwareKeyboardOnly) {
      child = CustomTextEdit(
        key: _customTextEditKey,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        inputType: widget.keyboardType,
        keyboardAppearance: widget.keyboardAppearance,
        deleteDetection: widget.deleteDetection,
        naturalText: widget.naturalText,
        onInsert: _onInsert,
        onDelete: () {
          _scrollToBottom();
          widget.terminal.keyInput(TerminalKey.backspace);
        },
        onMoveCaret: (steps) {
          final key = steps < 0
              ? TerminalKey.arrowLeft
              : TerminalKey.arrowRight;
          for (var i = 0; i < steps.abs(); i++) {
            widget.terminal.keyInput(key);
          }
        },
        onComposing: _onComposing,
        onAction: (action) {
          _scrollToBottom();
          // Android sends TextInputAction.newline when the user presses the virtual keyboard's enter key.
          if (action == TextInputAction.done ||
              action == TextInputAction.newline) {
            _onReturn(_ReturnSource.action);
          }
        },
        onKeyEvent: _handleKeyEvent,
        readOnly: widget.readOnly,
        child: child,
      );
    } else if (!widget.readOnly) {
      // Only listen for key input from a hardware keyboard.
      child = CustomKeyboardListener(
        child: child,
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        onInsert: _onInsert,
        onComposing: _onComposing,
        onKeyEvent: _handleKeyEvent,
      );
    }

    child = TerminalActions(
      terminal: widget.terminal,
      controller: _controller,
      child: child,
    );

    child = KeyboardVisibilty(onKeyboardShow: _onKeyboardShow, child: child);

    child = TerminalGestureHandler(
      terminalView: this,
      terminalController: _controller,
      scrollController: _scrollController,
      onSelectionDragChanged: widget.onSelectionDragChanged,
      onTapUp: _onTapUp,
      onSingleTapUp: _onSingleTapUp,
      onTapDown: _onTapDown,
      onSecondaryTapDown: widget.onSecondaryTapDown != null
          ? _onSecondaryTapDown
          : null,
      onSecondaryTapUp: widget.onSecondaryTapUp != null
          ? _onSecondaryTapUp
          : null,
      onTertiaryTapDown: _onTertiaryTapDown,
      onTertiaryTapUp: _onTertiaryTapUp,
      readOnly: widget.readOnly,
      child: child,
    );

    child = MouseRegion(cursor: widget.mouseCursor, child: child);

    child = Container(
      color: widget.theme.background.withValues(
        alpha: widget.backgroundOpacity,
      ),
      padding: widget.padding,
      child: child,
    );

    return child;
  }

  void requestKeyboard() {
    _customTextEditKey.currentState?.requestKeyboard();
  }

  void closeKeyboard() {
    _customTextEditKey.currentState?.closeKeyboard();
  }

  /// Whether what is being sent to the program right now was typed on the
  /// on-screen keyboard, with [TerminalView.naturalText].
  bool get isSendingTypedText =>
      _customTextEditKey.currentState?.isTyping ?? false;

  /// Tells the on-screen keyboard that the line is no longer what it typed,
  /// so it corrects nothing in it. Does nothing without
  /// [TerminalView.naturalText].
  void forgetTypedText() => _customTextEditKey.currentState?.forgetText();

  Rect get cursorRect {
    return renderTerminal.cursorOffset & renderTerminal.cellSize;
  }

  Rect get globalCursorRect {
    return renderTerminal.localToGlobal(renderTerminal.cursorOffset) &
        renderTerminal.cellSize;
  }

  void _onTapUp(TapUpDetails details) {
    final offset = renderTerminal.getCellOffset(details.localPosition);
    widget.onTapUp?.call(details, offset);
  }

  bool _clearedSelectionOnTapDown = false;

  void _onTapDown(_) {
    _clearedSelectionOnTapDown = _controller.selection != null;
    if (_clearedSelectionOnTapDown) {
      _controller.clearSelection();
    }
  }

  // Raising the keyboard from onTapDown would pop it for a touch that turns
  // into a long-press-to-select; this fires only once the gesture arena has
  // settled on a real tap. onTapDown already cleared the selection for this
  // same tap, so go by whether there *was* one.
  void _onSingleTapUp(_) {
    if (_clearedSelectionOnTapDown) return;
    if (!widget.hardwareKeyboardOnly) {
      _customTextEditKey.currentState?.requestKeyboard();
    } else {
      _focusNode.requestFocus();
    }
  }

  void _onSecondaryTapDown(TapDownDetails details) {
    final offset = renderTerminal.getCellOffset(details.localPosition);
    widget.onSecondaryTapDown?.call(details, offset);
  }

  void _onSecondaryTapUp(TapUpDetails details) {
    final offset = renderTerminal.getCellOffset(details.localPosition);
    widget.onSecondaryTapUp?.call(details, offset);
  }

  void _onTertiaryTapDown(TapDownDetails details) {
    final offset = renderTerminal.getCellOffset(details.localPosition);
    widget.onTertiaryTapDown?.call(details, offset);
  }

  void _onTertiaryTapUp(TapUpDetails details) {
    final offset = renderTerminal.getCellOffset(details.localPosition);
    widget.onTertiaryTapUp?.call(details, offset);
  }

  bool get hasInputConnection {
    return _customTextEditKey.currentState?.hasInputConnection == true;
  }

  /// Where the return key reached us from, and when, for [_onReturn].
  _ReturnSource? _lastReturn;
  Timer? _returnEchoTimer;

  /// One press of the return key as Enter.
  ///
  /// iOS reports a press twice - as the newline action and as "\n" typed
  /// into the field - in either order, where Android sends only the action.
  /// The second report from the other source, close behind the first, is
  /// that same press and is dropped. Two from the same source are two
  /// presses.
  void _onReturn(_ReturnSource source) {
    final last = _lastReturn;
    _returnEchoTimer?.cancel();
    if (last != null && last != source) {
      _lastReturn = null;
      return;
    }
    _lastReturn = source;
    _returnEchoTimer = Timer(
      const Duration(milliseconds: 100),
      () => _lastReturn = null,
    );
    widget.terminal.keyInput(TerminalKey.enter);
  }

  void _onInsert(String text) {
    if (text == '\n') {
      _onReturn(_ReturnSource.text);
      _scrollToBottom();
      return;
    }
    final key = charToTerminalKey(text.trim());

    // On mobile platforms there is no guarantee that virtual keyboard will
    // generate hardware key events. So we need first try to send the key
    // as a hardware key event. If it fails, then we send it as a text input.
    final consumed = key == null ? false : widget.terminal.keyInput(key);

    if (!consumed) {
      widget.terminal.textInput(text);
    }

    _scrollToBottom();
  }

  void _onComposing(String? text) {
    setState(() => _composingText = text);
  }

  KeyEventResult _handleKeyEvent(FocusNode focusNode, KeyEvent event) {
    final resultOverride = widget.onKeyEvent?.call(focusNode, event);
    if (resultOverride != null && resultOverride != KeyEventResult.ignored) {
      return resultOverride;
    }

    // ignore: invalid_use_of_protected_member
    final shortcutResult = _shortcutManager.handleKeypress(
      focusNode.context!,
      event,
    );

    if (shortcutResult != KeyEventResult.ignored) {
      return shortcutResult;
    }

    if (event is KeyUpEvent) {
      return KeyEventResult.ignored;
    }

    final key = keyToTerminalKey(event.logicalKey);

    if (key == null) {
      return KeyEventResult.ignored;
    }

    final handled = widget.terminal.keyInput(
      key,
      ctrl: HardwareKeyboard.instance.isControlPressed,
      alt: HardwareKeyboard.instance.isAltPressed,
      shift: HardwareKeyboard.instance.isShiftPressed,
    );

    if (handled) {
      _scrollToBottom();
    }

    return handled ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  void _onKeyboardShow() {
    if (_focusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }
  }

  void _onEditableRect(Rect rect, Rect caretRect) {
    _customTextEditKey.currentState?.setEditableRect(rect, caretRect);
  }

  /// Back to where the view rests while it follows the output - the end,
  /// unless a resize is being held back; see
  /// [RenderTerminal.restingScrollOffset].
  void _scrollToBottom() {
    final position = _scrollableKey.currentState?.position;
    if (position != null) {
      position.jumpTo(
        _viewportKey.currentContext == null
            ? position.maxScrollExtent
            : renderTerminal.restingScrollOffset,
      );
    }
  }
}

class _TerminalView extends LeafRenderObjectWidget {
  const _TerminalView({
    super.key,
    required this.terminal,
    required this.controller,
    required this.offset,
    required this.padding,
    required this.autoResize,
    required this.textStyle,
    required this.textScaler,
    required this.theme,
    required this.focusNode,
    required this.cursorType,
    required this.alwaysShowCursor,
    required this.blinkInterval,
    required this.resizeSettleDelay,
    required this.glyphAtlas,
    required this.devicePixelRatio,
    this.onEditableRect,
    this.composingText,
    this.foregroundPainter,
  });

  final Terminal terminal;

  final TerminalController controller;

  final ViewportOffset offset;

  final EdgeInsets padding;

  final bool autoResize;

  final TerminalStyle textStyle;

  final TextScaler textScaler;

  final TerminalTheme theme;

  final FocusNode focusNode;

  final TerminalCursorType cursorType;

  final bool alwaysShowCursor;

  final Duration? blinkInterval;

  final Duration resizeSettleDelay;

  final bool glyphAtlas;

  final double devicePixelRatio;

  final EditableRectCallback? onEditableRect;

  final String? composingText;

  final TerminalForegroundPainter? foregroundPainter;

  @override
  RenderTerminal createRenderObject(BuildContext context) {
    return RenderTerminal(
      terminal: terminal,
      controller: controller,
      offset: offset,
      padding: padding,
      autoResize: autoResize,
      textStyle: textStyle,
      textScaler: textScaler,
      theme: theme,
      focusNode: focusNode,
      cursorType: cursorType,
      alwaysShowCursor: alwaysShowCursor,
      blinkInterval: blinkInterval,
      resizeSettleDelay: resizeSettleDelay,
      glyphAtlas: glyphAtlas,
      devicePixelRatio: devicePixelRatio,
      onEditableRect: onEditableRect,
      composingText: composingText,
      foregroundPainter: foregroundPainter,
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderTerminal renderObject) {
    renderObject
      ..terminal = terminal
      ..controller = controller
      ..offset = offset
      ..padding = padding
      ..autoResize = autoResize
      ..textStyle = textStyle
      ..textScaler = textScaler
      ..theme = theme
      ..focusNode = focusNode
      ..cursorType = cursorType
      ..alwaysShowCursor = alwaysShowCursor
      ..blinkInterval = blinkInterval
      ..resizeSettleDelay = resizeSettleDelay
      ..glyphAtlas = glyphAtlas
      ..devicePixelRatio = devicePixelRatio
      ..onEditableRect = onEditableRect
      ..composingText = composingText
      ..foregroundPainter = foregroundPainter;
  }
}

enum _ReturnSource { action, text }
