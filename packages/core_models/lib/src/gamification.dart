/// XP que otorga completar un ejercicio o cancion. Simple por ahora
/// (el puntaje del intento, redondeado): alcanza para tener un sistema
/// de niveles funcionando; se puede sofisticar mas adelante (Etapa 19
/// solo pide preparar la arquitectura, no el catalogo final de logros).
int xpForScore(double overallScorePercent) => overallScorePercent.round();

/// Nivel simple: cada 500 XP acumulados sube un nivel, arrancando en 1.
int levelForXp(int totalXp) => (totalXp ~/ 500) + 1;

/// XP que faltan para el proximo nivel.
int xpToNextLevel(int totalXp) => 500 - (totalXp % 500);
