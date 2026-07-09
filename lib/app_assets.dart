/// Central registry of asset paths.
///
/// Every widget that renders an image must go through a constant
/// here — never a hardcoded `Image.asset('assets/...')`.
class AppAssets {
  AppAssets._();

  static const String _extra = 'assets/CCTV_Drift_Chase_additional_assets';
  static const String _gameplay = 'assets/CCTV_Drift_Chase_gameplay_assets';
  static const String _cropped = 'assets/gameplay_cropped';

  // Branding / shell backgrounds
  static const String gameName = '$_extra/Game_Name.webp';

  static const String verticalLoading =
      '$_extra/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      '$_extra/Horizontal_Loading_Screen.webp';

  static const String verticalNoWifi = '$_extra/Vertical_Nowifi_Screen.webp';
  static const String horizontalNoWifi =
      '$_extra/Horizontal_Nowifi_Screen.webp';

  static const String verticalNotifications =
      '$_extra/Vertical_Notifications_Screen.webp';
  static const String horizontalNotifications =
      '$_extra/Horizontal_Notifications_Screen.webp';

  // Gameplay backgrounds
  static const String bg1 = '$_gameplay/bg1_asset.webp';
  static const String bg2 = '$_gameplay/bg2_asset.webp';
  static const String bg3 = '$_gameplay/bg3_asset.webp';

  // Sprites
  static const String car = '$_cropped/car.png';
  static const String police = '$_cropped/police.png';
  static const String finish = '$_cropped/finish.png';
  static const String barrier = '$_cropped/barrier.png';

  static const String obstacleBlockOrange = '$_cropped/obstacle_00.png';
  static const String obstacleBlockRed = '$_cropped/obstacle_01.png';
  static const String obstacleCone = '$_cropped/obstacle_03.png';
  static const String obstacleBarrierLow = '$_cropped/obstacle_08.png';
  static const String obstacleBarrel = '$_cropped/obstacle_13.png';

  /// Every image decoded before the native game starts.
  static const List<String> preloadImages = <String>[
    gameName,
    bg1,
    bg2,
    bg3,
    car,
    police,
    finish,
    barrier,
    obstacleBlockOrange,
    obstacleBlockRed,
    obstacleCone,
    obstacleBarrierLow,
    obstacleBarrel,
  ];
}
