import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

void main() {
  test('Profile.fromJson parsea columnas de Supabase', () {
    final profile = Profile.fromJson({
      'id': 'user-1',
      'full_name': 'Sebastian',
      'avatar_url': null,
      'auth_provider': 'google',
      'settings': <String, dynamic>{},
      'created_at': '2026-09-22T00:00:00Z',
      'updated_at': '2026-09-22T00:00:00Z',
    });

    expect(profile.id, 'user-1');
    expect(profile.fullName, 'Sebastian');
    expect(profile.authProvider, 'google');
  });

  test('Entitlement.fromJson reconoce plan pro', () {
    final entitlement = Entitlement.fromJson({
      'user_id': 'user-1',
      'plan': 'pro',
      'source': 'google_play',
      'expires_at': null,
      'updated_at': '2026-09-22T00:00:00Z',
    });

    expect(entitlement.isPro, isTrue);
  });

  test('VocalRangeResult calcula el rango en semitonos', () {
    final result = VocalRangeResult.fromJson({
      'id': 'r-1',
      'user_id': 'user-1',
      'lowest_note_midi': 43, // G2
      'highest_note_midi': 64, // E4
      'tested_at': '2026-09-22T00:00:00Z',
    });

    expect(result.rangeSemitones, 21);
  });

  test('VoiceTypeEstimate.fromJson mapea enum estimated_type', () {
    final estimate = VoiceTypeEstimate.fromJson({
      'id': 'e-1',
      'user_id': 'user-1',
      'estimated_type': 'baritono',
      'basis': 'rango_cantado',
      'created_at': '2026-09-22T00:00:00Z',
    });

    expect(estimate.estimatedType, VoiceType.baritono);
    expect(estimate.basis, EstimateBasis.rangoCantado);
  });

  test('Song.fromJson mapea license_type', () {
    final song = Song.fromJson({
      'id': 's-1',
      'title': 'Ejercicio 1',
      'artist': 'Vocal Trainer',
      'difficulty': 2,
      'key_signature': 'C',
      'lowest_note_midi': 60,
      'highest_note_midi': 72,
      'duration_seconds': 120,
      'license_type': 'ejercicio_interno',
      'audio_url': null,
      'lyrics_and_melody': null,
      'created_at': '2026-09-22T00:00:00Z',
    });

    expect(song.licenseType, LicenseType.ejercicioInterno);
  });

  test('midiToNoteName mapea octavas correctamente', () {
    expect(midiToNoteName(60), 'C4');
    expect(midiToNoteName(69), 'A4');
    expect(midiToNoteName(43), 'G2');
    expect(midiToNoteName(64), 'E4');
  });

  test('gamificacion: xp y nivel escalan de a 500', () {
    expect(xpForScore(87.4), 87);
    expect(levelForXp(0), 1);
    expect(levelForXp(499), 1);
    expect(levelForXp(500), 2);
    expect(xpToNextLevel(450), 50);
  });
}
