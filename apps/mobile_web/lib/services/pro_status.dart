import 'dart:async';

import 'package:core_models/core_models.dart';
import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';


import '../l10n/l10n.dart';

/// StarsVoice Pro en este celular: suscripcion mensual de Google Play (USD 1,80)
/// o un plan otorgado por StarsVoice (entitlements/{uid} en Firestore, que solo
/// puede escribir el administrador: cuentas de revision, regalos, etc.). Pro quita la publicidad, deja grabar videos sin
/// la marca de agua y abre el coach personal.
///
/// La compra se verifica con Google Play en el celular (restaurar compras al
/// abrir la app). No hay servidor propio que valide recibos todavia.
class ProStatus {
  ProStatus._();

  /// Producto de suscripcion a crear en Play Console (USD 1,80 por mes).
  static const productId = 'starsvoice_pro_mensual';

  static final active = ValueNotifier<bool>(false);

  static bool get _hasStore =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// En iPhone los textos nombran la App Store (Apple rechaza que digan Google Play).
  static String store(String text) => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
      ? text.replaceAll('Google Play', 'App Store').replaceAll('Play Store', 'App Store').replaceAll('GOOGLE PLAY', 'APP STORE').replaceAll('1,80', '2,99').replaceAll('1.80', '2.99')
      : text;

  static bool _play = false;
  static bool _granted = false;

  static void _refresh() => active.value = _play || _granted;

  /// Plan otorgado por StarsVoice a la cuenta que inicio sesion.
  static void applyEntitlement(Entitlement entitlement) {
    _granted = entitlement.plan == Plan.pro;
    _refresh();
  }

  /// Al cerrar sesion se pierde lo otorgado a esa cuenta.
  static void clearGrant() {
    _granted = false;
    _refresh();
  }

  /// Si el usuario Pro eligio grabar sin la marca de agua.
  static final hideWatermark = ValueNotifier<bool>(false);

  static bool get isPro => active.value;

  /// La marca de agua sale en el video salvo que sea Pro y la haya sacado.
  static bool get watermarkHidden => active.value && hideWatermark.value;

  static const _activeKey = 'pro_active_v1';
  static const _watermarkKey = 'pro_hide_watermark_v1';

  static StreamSubscription<List<PurchaseDetails>>? _sub;
  static bool _restoredSomething = false;

  /// Al abrir la app: lo guardado + lo que diga Google Play.
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _play = prefs.getBool(_activeKey) ?? false;
      _refresh();
      hideWatermark.value = prefs.getBool(_watermarkKey) ?? false;
    } catch (_) {}
    if (!_hasStore) return;
    try {
      _sub ??= InAppPurchase.instance.purchaseStream.listen(_onPurchases, onError: (_) {});
      if (!await InAppPurchase.instance.isAvailable()) return;
      _restoredSomething = false;
      await InAppPurchase.instance.restorePurchases();
      // Google Play devuelve solo las suscripciones vigentes: si en unos
      // segundos no aparece la nuestra, se cancelo o vencio.
      Future.delayed(const Duration(seconds: 8), () {
        if (!_restoredSomething) _setActive(false);
      });
    } catch (_) {}
  }

  static Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.productID != productId) continue;
      if (purchase.status == PurchaseStatus.purchased || purchase.status == PurchaseStatus.restored) {
        _restoredSomething = true;
        await _setActive(true);
      }
      if (purchase.pendingCompletePurchase) {
        try {
          await InAppPurchase.instance.completePurchase(purchase);
        } catch (_) {}
      }
    }
  }

  static Future<void> _setActive(bool value) async {
    _play = value;
    _refresh();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_activeKey, value);
    } catch (_) {}
  }

  /// Precio que muestra Google Play (en la moneda del usuario), o null.
  static Future<ProductDetails?> product() async {
    if (!_hasStore) return null;
    try {
      if (!await InAppPurchase.instance.isAvailable()) return null;
      final response = await InAppPurchase.instance.queryProductDetails({productId});
      return response.productDetails.isEmpty ? null : response.productDetails.first;
    } catch (_) {
      return null;
    }
  }

  /// Abre la compra de Google Play. Devuelve un mensaje si no se puede.
  static Future<String?> subscribe() async {
    final details = await product();
    if (details == null) {
      return store(t('La suscripción por Google Play se activa cuando StarsVoice esté publicada en Play Store.'));
    }
    try {
      final started = await InAppPurchase.instance.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: details),
      );
      return started ? null : store(t('No se pudo abrir la compra de Google Play.'));
    } catch (_) {
      return store(t('No se pudo abrir la compra de Google Play.'));
    }
  }

  static Future<void> restore() async {
    try {
      await InAppPurchase.instance.restorePurchases();
    } catch (_) {}
  }

  static Future<void> setHideWatermark(bool value) async {
    hideWatermark.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_watermarkKey, value);
    } catch (_) {}
  }
}
