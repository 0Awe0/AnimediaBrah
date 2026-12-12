class ActivityStreak {
  const ActivityStreak({required this.current, required this.best});

  factory ActivityStreak.fromDays(Iterable<int> days, {required int today}) {
    final sorted = (days.where((day) => day <= today).toSet().toList()..sort());
    var run = 0;
    var best = 0;
    int? previous;
    for (final day in sorted) {
      run = previous == day - 1 ? run + 1 : 1;
      if (run > best) best = run;
      previous = day;
    }
    final current = previous == today || previous == today - 1 ? run : 0;
    return ActivityStreak(current: current, best: best);
  }

  final int current;
  final int best;
}
