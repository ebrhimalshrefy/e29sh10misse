import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/network/network_service.dart';

/// راية عامة تظهر تلقائياً أعلى جميع الشاشات عند انقطاع الاتصال بالإنترنت.
class GlobalConnectionBanner extends StatelessWidget {
  const GlobalConnectionBanner({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<NetworkService>()) {
      return child;
    }

    final networkService = Get.find<NetworkService>();

    return Column(
      children: [
        Obx(() {
          final isOnline = networkService.isOnline.value;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: isOnline
                ? const SizedBox.shrink()
                : Material(
                    key: const ValueKey('offline-banner'),
                    color: const Color(0xFFB91C1C),
                    child: SafeArea(
                      bottom: false,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.wifi_off_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'أنت تعمل الآن في وضع عدم الاتصال — سيتم حفظ التغييرات ومزامنتها تلقائياً',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () => networkService.checkConnection(),
                              borderRadius: BorderRadius.circular(8),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Text(
                                  'فحص',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    decoration: TextDecoration.underline,
                                    decorationColor: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          );
        }),
        Expanded(
          child: Obx(() {
            final isOffline = !networkService.isOnline.value;
            return MediaQuery.removePadding(
              context: context,
              removeTop: isOffline,
              child: child,
            );
          }),
        ),
      ],
    );
  }
}
