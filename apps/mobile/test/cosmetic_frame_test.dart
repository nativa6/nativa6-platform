import 'package:flutter_test/flutter_test.dart';
import 'package:nativa6_mobile/cosmetic_frame.dart';

void main() {
  group('hasRenderableCosmeticFrame', () {
    test('renders uploaded frame assets', () {
      expect(
        hasRenderableCosmeticFrame(assetUrl: ' https://cdn.example/frame.png '),
        isTrue,
      );
    });

    test('renders built-in animated frame without an asset URL', () {
      expect(
        hasRenderableCosmeticFrame(animationKey: 'admin_3d_frame_loop'),
        isTrue,
      );
    });

    test('does not render when there is no asset or built-in animation', () {
      expect(hasRenderableCosmeticFrame(), isFalse);
      expect(
        hasRenderableCosmeticFrame(assetUrl: ' ', animationKey: 'unknown'),
        isFalse,
      );
    });
  });
}
