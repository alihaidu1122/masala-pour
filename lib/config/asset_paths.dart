/// Central paths for image assets under `assets/images/`.
///
/// Swap files here (or rename assets) without hunting through widgets.
abstract final class AssetPaths {
  static const String _root = 'assets/images';

  static const String appLogo = '$_root/app_logo.png';
  static const String play = '$_root/btn_play.png';
  static const String restart = '$_root/btn_restart.png';
  static const String undo = '$_root/btn_undo.png';
  static const String addJar = '$_root/btn_add_jar.png';
  static const String skip = '$_root/btn_fast_forward.png';
  static const String settings = '$_root/icon_settings.png';
  static const String shop = '$_root/icon_shop.png';
  static const String daily = '$_root/icon_calendar.png';
  static const String lock = '$_root/icon_lock.png';
  static const String starOn = '$_root/star_filled.png';
  static const String starOff = '$_root/star_empty.png';
  static const String hand = '$_root/hand_pointer.png';

  /// Hint bulb button. Optional: a lightbulb icon is drawn until it exists.
  static const String hint = '$_root/btn_hint.png';
}
