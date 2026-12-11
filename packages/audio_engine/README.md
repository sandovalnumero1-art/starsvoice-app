# audio_engine

Motor de audio de Vocal Trainer: deteccion de pitch (algoritmo YIN),
analisis de voz por habla, prueba de rango vocal, estimacion de tipo
de voz, evaluacion de ejercicios y canciones. Dart puro, sin
dependencias de Flutter -- se testea con `dart test`, sin emulador ni
dispositivo.

Componentes principales (`lib/src/`): `PitchDetector`, `FrequencyToNote`,
`VoiceAnalyzer`, `VocalRangeTest`, `PitchExerciseEngine`, `SongTimeline`,
`MicrophoneManager`/`MicrophonePermission` (abstracciones que implementa
la app).
