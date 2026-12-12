import 'dart:async';
import 'dart:js_interop';

import '../domain/billing.dart';
import 'hosted_overlay.dart';

/// Le script officiel de Paddle.js. Il ne vient jamais du paquet : le
/// fournisseur le met a jour pour ses regles de securite.
const String _scriptUrl = 'https://cdn.paddle.com/paddle/v2/paddle.js';

@JS('Paddle')
external _Paddle? get _paddle;

@JS('document')
external _Document get _document;

extension type _Paddle._(JSObject _) implements JSObject {
  @JS('Environment')
  external _Environment get environment;
  @JS('Checkout')
  external _Checkout get checkout;
  // ignore: non_constant_identifier_names
  external void Initialize(_InitOptions options);
}

extension type _Environment._(JSObject _) implements JSObject {
  external void set(String environment);
}

extension type _Checkout._(JSObject _) implements JSObject {
  external void open(_OpenOptions options);
}

extension type _InitOptions._(JSObject _) implements JSObject {
  external factory _InitOptions({String token, JSFunction eventCallback});
}

extension type _Settings._(JSObject _) implements JSObject {
  external factory _Settings({
    String displayMode,
    String variant,
    String locale,
  });
}

extension type _OpenOptions._(JSObject _) implements JSObject {
  external factory _OpenOptions({String transactionId, _Settings settings});
}

extension type _Event._(JSObject _) implements JSObject {
  external String? get name;
}

extension type _Script._(JSObject _) implements JSObject {
  external set src(String value);
  external set async(bool value);
  external set onload(JSFunction value);
  external set onerror(JSFunction value);
}

extension type _Document._(JSObject _) implements JSObject {
  external _Script createElement(String tag);
  external _Head get head;
}

extension type _Head._(JSObject _) implements JSObject {
  external void appendChild(JSObject child);
}

HostedOverlay createPlatformOverlay() => _WebOverlay();

class _WebOverlay implements HostedOverlay {
  Future<bool>? _loading;
  String? _initializedWith;

  /// La page de paiement ouverte, s'il y en a une. Paddle.js ne s'initialise
  /// qu'une fois : un seul rappel, qui parle a la page courante.
  Completer<OverlayOutcome>? _current;
  bool _completed = false;

  @override
  bool get isSupported => true;

  Future<bool> _loadScript() {
    if (_paddle != null) return Future<bool>.value(true);
    return _loading ??= _inject();
  }

  Future<bool> _inject() {
    final done = Completer<bool>();
    final script = _document.createElement('script')
      ..src = _scriptUrl
      ..async = true
      ..onload = (() => done.complete(true)).toJS
      ..onerror = (() => done.complete(false)).toJS;
    _document.head.appendChild(script);
    return done.future.then((ok) {
      if (!ok) _loading = null;
      return ok;
    });
  }

  void _onEvent(_Event event) {
    final current = _current;
    if (current == null || current.isCompleted) return;
    switch (event.name) {
      case 'checkout.completed':
        _completed = true;
        current.complete(OverlayOutcome.completed);
      case 'checkout.closed':
        current.complete(
          _completed ? OverlayOutcome.completed : OverlayOutcome.closed,
        );
      case 'checkout.error':
        current.complete(OverlayOutcome.unavailable);
    }
  }

  @override
  Future<OverlayOutcome> open(
    CheckoutOverlay overlay, {
    required String locale,
  }) async {
    if (!await _loadScript()) return OverlayOutcome.unavailable;
    final paddle = _paddle;
    if (paddle == null) return OverlayOutcome.unavailable;

    try {
      if (_initializedWith == null) {
        if (overlay.sandbox) paddle.environment.set('sandbox');
        paddle.Initialize(
          _InitOptions(
            token: overlay.clientToken,
            eventCallback: _onEvent.toJS,
          ),
        );
        _initializedWith = overlay.clientToken;
      }

      _current?.complete(OverlayOutcome.closed);
      final current = _current = Completer<OverlayOutcome>();
      _completed = false;

      paddle.checkout.open(
        _OpenOptions(
          transactionId: overlay.transactionId,
          settings: _Settings(
            displayMode: 'overlay',
            variant: 'one-page',
            locale: locale,
          ),
        ),
      );
      return await current.future;
    } on Object {
      return OverlayOutcome.unavailable;
    }
  }
}
