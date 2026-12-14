/// User-tunable reminder schedule. Each entry maps to one recurring local
/// notification channel in `NotificationService`.
class ReminderPrefs {
  const ReminderPrefs({
    this.workoutEnabled = true,
    this.workoutHour = 18,
    this.workoutMinute = 0,
    this.mealsEnabled = true,
    this.breakfastHour = 8,
    this.lunchHour = 13,
    this.dinnerHour = 20,
    this.waterEnabled = true,
    this.waterEveryHours = 2,
    this.waterStartHour = 9,
    this.waterEndHour = 21,
    this.weighInEnabled = true,
    this.weighInWeekday = DateTime.monday,
    this.weighInHour = 7,
    this.motivationEnabled = true,
    this.motivationHour = 6,
    this.arenaEnabled = true,
    this.streakGuardEnabled = true,
  });

  final bool workoutEnabled;
  final int workoutHour;
  final int workoutMinute;

  final bool mealsEnabled;
  final int breakfastHour;
  final int lunchHour;
  final int dinnerHour;

  final bool waterEnabled;
  final int waterEveryHours;
  final int waterStartHour;
  final int waterEndHour;

  final bool weighInEnabled;
  final int weighInWeekday;
  final int weighInHour;

  /// The daily 6am "here's your line for today" push.
  final bool motivationEnabled;
  final int motivationHour;

  /// "Someone passed you in the arena" alerts.
  final bool arenaEnabled;

  /// Evening nudge when the day is about to break a streak.
  final bool streakGuardEnabled;

  ReminderPrefs copyWith({
    bool? workoutEnabled,
    int? workoutHour,
    int? workoutMinute,
    bool? mealsEnabled,
    int? breakfastHour,
    int? lunchHour,
    int? dinnerHour,
    bool? waterEnabled,
    int? waterEveryHours,
    int? waterStartHour,
    int? waterEndHour,
    bool? weighInEnabled,
    int? weighInWeekday,
    int? weighInHour,
    bool? motivationEnabled,
    int? motivationHour,
    bool? arenaEnabled,
    bool? streakGuardEnabled,
  }) => ReminderPrefs(
    workoutEnabled: workoutEnabled ?? this.workoutEnabled,
    workoutHour: workoutHour ?? this.workoutHour,
    workoutMinute: workoutMinute ?? this.workoutMinute,
    mealsEnabled: mealsEnabled ?? this.mealsEnabled,
    breakfastHour: breakfastHour ?? this.breakfastHour,
    lunchHour: lunchHour ?? this.lunchHour,
    dinnerHour: dinnerHour ?? this.dinnerHour,
    waterEnabled: waterEnabled ?? this.waterEnabled,
    waterEveryHours: waterEveryHours ?? this.waterEveryHours,
    waterStartHour: waterStartHour ?? this.waterStartHour,
    waterEndHour: waterEndHour ?? this.waterEndHour,
    weighInEnabled: weighInEnabled ?? this.weighInEnabled,
    weighInWeekday: weighInWeekday ?? this.weighInWeekday,
    weighInHour: weighInHour ?? this.weighInHour,
    motivationEnabled: motivationEnabled ?? this.motivationEnabled,
    motivationHour: motivationHour ?? this.motivationHour,
    arenaEnabled: arenaEnabled ?? this.arenaEnabled,
    streakGuardEnabled: streakGuardEnabled ?? this.streakGuardEnabled,
  );

  Map<String, dynamic> toJson() => {
    'workoutEnabled': workoutEnabled,
    'workoutHour': workoutHour,
    'workoutMinute': workoutMinute,
    'mealsEnabled': mealsEnabled,
    'breakfastHour': breakfastHour,
    'lunchHour': lunchHour,
    'dinnerHour': dinnerHour,
    'waterEnabled': waterEnabled,
    'waterEveryHours': waterEveryHours,
    'waterStartHour': waterStartHour,
    'waterEndHour': waterEndHour,
    'weighInEnabled': weighInEnabled,
    'weighInWeekday': weighInWeekday,
    'weighInHour': weighInHour,
    'motivationEnabled': motivationEnabled,
    'motivationHour': motivationHour,
    'arenaEnabled': arenaEnabled,
    'streakGuardEnabled': streakGuardEnabled,
  };

  factory ReminderPrefs.fromJson(Map<dynamic, dynamic> j) => ReminderPrefs(
    workoutEnabled: j['workoutEnabled'] as bool? ?? true,
    workoutHour: (j['workoutHour'] as num?)?.toInt() ?? 18,
    workoutMinute: (j['workoutMinute'] as num?)?.toInt() ?? 0,
    mealsEnabled: j['mealsEnabled'] as bool? ?? true,
    breakfastHour: (j['breakfastHour'] as num?)?.toInt() ?? 8,
    lunchHour: (j['lunchHour'] as num?)?.toInt() ?? 13,
    dinnerHour: (j['dinnerHour'] as num?)?.toInt() ?? 20,
    waterEnabled: j['waterEnabled'] as bool? ?? true,
    waterEveryHours: (j['waterEveryHours'] as num?)?.toInt() ?? 2,
    waterStartHour: (j['waterStartHour'] as num?)?.toInt() ?? 9,
    waterEndHour: (j['waterEndHour'] as num?)?.toInt() ?? 21,
    weighInEnabled: j['weighInEnabled'] as bool? ?? true,
    weighInWeekday: (j['weighInWeekday'] as num?)?.toInt() ?? DateTime.monday,
    weighInHour: (j['weighInHour'] as num?)?.toInt() ?? 7,
    motivationEnabled: j['motivationEnabled'] as bool? ?? true,
    motivationHour: (j['motivationHour'] as num?)?.toInt() ?? 6,
    arenaEnabled: j['arenaEnabled'] as bool? ?? true,
    streakGuardEnabled: j['streakGuardEnabled'] as bool? ?? true,
  );
}

/// One line in the AI coach conversation.
class CoachMessage {
  const CoachMessage({
    required this.id,
    required this.text,
    required this.fromCoach,
    required this.at,
    this.pending = false,
    this.note = '',
  });

  final String id;
  final String text;
  final bool fromCoach;
  final DateTime at;
  final bool pending;

  /// Why this answer is not the usual one: cut off, or from the phone because
  /// the cloud coach could not be reached.
  final String note;

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'fromCoach': fromCoach,
    'at': at.toIso8601String(),
    if (note.isNotEmpty) 'note': note,
  };

  factory CoachMessage.fromJson(Map<dynamic, dynamic> j) => CoachMessage(
    id: j['id'] as String,
    text: j['text'] as String,
    fromCoach: j['fromCoach'] as bool? ?? true,
    at: DateTime.parse(j['at'] as String),
    note: j['note'] as String? ?? '',
  );
}
