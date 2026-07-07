/// Central registry of asset paths used across the app.
class AppAssets {
  AppAssets._();

  static const _additional = 'assets/CCTV_Drift_Chase_additional_assets';
  static const _gameplay = 'assets/CCTV_Drift_Chase_gameplay_assets';
  static const _cropped = 'assets/gameplay_cropped';

  // Branding / screens
  static const gameName = '$_additional/Game_Name.webp';
  static const verticalLoading = '$_additional/Vertical_Loading_Screen.webp';
  static const horizontalLoading = '$_additional/Horizontal_Loading_Screen.webp';

  // Backgrounds
  static const bg1 = '$_gameplay/bg1_asset.webp';
  static const bg2 = '$_gameplay/bg2_asset.webp';
  static const bg3 = '$_gameplay/bg3_asset.webp';

  // Sprites (trimmed)
  static const car = '$_cropped/car.png';
  static const police = '$_cropped/police.png';
  static const finish = '$_cropped/finish.png';
  static const barrier = '$_cropped/barrier.png';

  // Obstacles (cut from the sheet)
  static const obstacleBlockOrange = '$_cropped/obstacle_00.png';
  static const obstacleBlockRed = '$_cropped/obstacle_01.png';
  static const obstacleCone = '$_cropped/obstacle_03.png';
  static const obstacleBarrierLow = '$_cropped/obstacle_08.png';
  static const obstacleBarrel = '$_cropped/obstacle_13.png';

  /// Every image that should be decoded before gameplay starts.
  static const List<String> preloadImages = [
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
