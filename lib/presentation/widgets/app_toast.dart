import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Tono del aviso: informativo o de advertencia (ícono ámbar).
enum ToastTone { info, warning }

/// Aviso breve de la app, en lugar del `SnackBar` de Material.
///
/// Mismo lenguaje que el globo «Ver buses cerca de ti» (`MapHintBubble`):
/// pizarra oscura, texto blanco en negrita y sombra suave. Sale arriba, bajo
/// el área segura: abajo lo taparían la hoja «Formas de llegar» y los
/// botones del mapa. Uno a la vez (el nuevo reemplaza al anterior); se va
/// solo tras [duration] o al tocarlo. Los lectores de pantalla lo leen al
/// aparecer (`liveRegion`).
void showAppToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.info_outline_rounded,
  ToastTone tone = ToastTone.info,
  Duration duration = const Duration(seconds: 3),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _current?.remove();
  late final _ToastHandle handle;
  final entry = OverlayEntry(
    builder: (_) => _ToastView(
      key: handle.key,
      message: message,
      icon: icon,
      tone: tone,
      duration: duration,
      onGone: () => handle.remove(),
    ),
  );
  handle = _ToastHandle(entry);
  _current = handle;
  overlay.insert(entry);
}

_ToastHandle? _current;

class _ToastHandle {
  _ToastHandle(this.entry);

  final OverlayEntry entry;
  final key = GlobalKey<_ToastViewState>();
  bool _removed = false;

  void remove() {
    if (_removed) return;
    _removed = true;
    entry.remove();
    if (identical(_current, this)) _current = null;
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    super.key,
    required this.message,
    required this.icon,
    required this.tone,
    required this.duration,
    required this.onGone,
  });

  final String message;
  final IconData icon;
  final ToastTone tone;
  final Duration duration;
  final VoidCallback onGone;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 160),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  Timer? _timer;
  bool _hiding = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
    _timer = Timer(widget.duration, hide);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // «Reducir movimiento»: aparece y se va sin desplazarse.
    if (MediaQuery.disableAnimationsOf(context)) _controller.value = 1;
  }

  Future<void> hide() async {
    if (_hiding) return;
    _hiding = true;
    _timer?.cancel();
    if (!MediaQuery.disableAnimationsOf(context)) await _controller.reverse();
    widget.onGone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + 8;
    final iconColor = widget.tone == ToastTone.warning
        ? AppColors.amber
        : Colors.white;
    return Positioned(
      top: top,
      left: 16,
      right: 16,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: FadeTransition(
              opacity: _curve,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, -0.4),
                  end: Offset.zero,
                ).animate(_curve),
                child: Semantics(
                  liveRegion: true,
                  button: true,
                  onTapHint: 'cerrar el aviso',
                  child: GestureDetector(
                    onTap: hide,
                    child: Material(
                      color: context.palette.inverse,
                      elevation: 6,
                      shadowColor: Colors.black38,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(widget.icon, size: 20, color: iconColor),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                widget.message,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
