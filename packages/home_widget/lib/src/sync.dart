part of '../sakina_home_widget.dart';

/// The channel the Android side listens on (MainActivity, then the widget
/// host). One method: hand over the record.
const kHomeWidgetChannel = 'com.sakina.sakina_mobile/home_widget';

/// What the app calls to put the widget's record on the platform.
abstract interface class HomeWidgetSync {
  Future<void> push(WidgetPayload payload);

  /// True when this launch came from a tap on the widget, and only once: the
  /// app then opens on its home screen instead of the tab it left open.
  Future<bool> consumeLaunchRequest();
}

/// The real one: a MethodChannel call that Android answers by storing the
/// record, redrawing every widget and arming the next refresh.
///
/// Failures are swallowed on purpose. A widget is a convenience; it must never
/// be the reason the app fails to open, and a build with no platform side
/// (the web app, a test) simply has no home screen to fill.
final class PlatformHomeWidgetSync implements HomeWidgetSync {
  const PlatformHomeWidgetSync({
    this.channel = const MethodChannel(kHomeWidgetChannel),
  });

  final MethodChannel channel;

  @override
  Future<void> push(WidgetPayload payload) async {
    try {
      await channel.invokeMethod<bool>('sync', payload.toJsonString());
    } on MissingPluginException {
      // No platform side here (web, tests, iOS).
    } on PlatformException {
      // The widget keeps whatever it already had.
    }
  }

  @override
  Future<bool> consumeLaunchRequest() async {
    try {
      return await channel.invokeMethod<bool>('consumeWidgetLaunch') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
