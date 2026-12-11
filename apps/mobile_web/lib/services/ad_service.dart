import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'pro_status.dart';

/// IDs de AdMob de StarsVoice (Android e iOS).
///
class _AdUnitIds {
  static String get interstitial =>
      Platform.isIOS ? 'ca-app-pub-3494432558624296/5732625556' : 'ca-app-pub-3494432558624296/8380758638';
  static String get banner =>
      Platform.isIOS ? 'ca-app-pub-3494432558624296/6798295214' : 'ca-app-pub-3494432558624296/6841492431';
}

/// Centraliza anuncios (banner e interstitial). Solo Android/iOS
/// (google_mobile_ads no soporta Web): todos los metodos son no-op en
/// kIsWeb. Los llamadores deben chequear el entitlement del usuario
/// (isPro) antes de invocar show* -- este servicio no conoce el plan.
///
/// IMPORTANTE (ver spec seccion 16): nunca llamar showInterstitial
/// durante una grabacion o a mitad de una cancion/ejercicio. Los
/// lugares correctos son despues de terminar (pantallas de resultado)
/// o entre pantallas gratuitas.
class AdService {
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (kIsWeb || _initialized) return;
    _initialized = true;
    // Consentimiento (GDPR/UMP): en Europa Google muestra su formulario
    // antes de pedir anuncios; en el resto no aparece nada.
    await _requestConsent();
    if (await ConsentInformation.instance.canRequestAds()) {
      await MobileAds.instance.initialize();
    }
  }

  static Future<void> _requestConsent() {
    final done = Completer<void>();
    void finish([_]) {
      if (!done.isCompleted) done.complete();
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired(finish),
      finish,
    );
    return done.future;
  }

  InterstitialAd? _interstitial;

  /// Precarga un interstitial para tenerlo listo cuando se necesite
  /// (por ejemplo, al arrancar un ejercicio, para mostrarlo recien al
  /// terminar sin esperar la carga en ese momento).
  Future<void> loadInterstitial() async {
    // Con StarsVoice Pro no hay publicidad.
    if (kIsWeb || ProStatus.isPro) return;
    await InterstitialAd.load(
      adUnitId: _AdUnitIds.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (_) => _interstitial = null,
      ),
    );
  }

  Future<void> showInterstitialIfReady() async {
    if (kIsWeb || _interstitial == null || ProStatus.isPro) return;
    final ad = _interstitial!;
    _interstitial = null;
    await ad.show();
  }

  BannerAd createBanner({required void Function(Ad) onLoaded, required void Function(Ad, LoadAdError) onFailed}) {
    return BannerAd(
      adUnitId: _AdUnitIds.banner,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(onAdLoaded: onLoaded, onAdFailedToLoad: onFailed),
    )..load();
  }
}
