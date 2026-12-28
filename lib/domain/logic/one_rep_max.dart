/// Estimated one-repetition maximum (Epley). Null outside 1 to 12 reps, where
/// the estimate is unreliable.
double? epley1Rm(double? loadKg, int? reps) {
  if (loadKg == null || reps == null || reps < 1 || reps > 12) return null;
  return reps == 1 ? loadKg : loadKg * (1 + reps / 30);
}
