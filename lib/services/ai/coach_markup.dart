/// Something the athlete can do straight from a reply.
///
/// Both coaches write these as `[[kind:value]]` at the end of their text, so
/// there is one parser, one set of buttons, and no second round trip for tool
/// calls. Ids are checked against the app's own data before a button appears.
enum CoachActionKind {
  /// Start a saved routine. Value: routine id.
  start,

  /// Open a ready-made home workout. Value: workout id.
  workout,

  /// Open a multi-week plan. Value: plan id.
  plan,

  /// Open the demo and how-to for a move. Value: exercise id.
  exercise,

  /// Open a part of the app. Value: one of [CoachAction.places].
  open,

  /// A follow-up question to offer. Value: the question itself.
  ask,
}

class CoachAction {
  const CoachAction(this.kind, this.value);

  final CoachActionKind kind;
  final String value;

  static const places = {
    'food',
    'progress',
    'week',
    'workouts',
    'devices',
    'weigh-in',
    'run',
    'build',
  };

  String get markup => '[[${kind.name}:$value]]';

  @override
  bool operator ==(Object other) =>
      other is CoachAction && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);
}

class CoachText {
  const CoachText(this.body, this.actions);

  final String body;
  final List<CoachAction> actions;

  static final _tag = RegExp(r'\[\[(\w+):([^\[\]\n]{1,120})\]\]');

  /// Splits a reply, finished or still arriving, into words and buttons.
  factory CoachText.parse(String raw) {
    final actions = <CoachAction>[];
    var body = raw.replaceAllMapped(_tag, (m) {
      final kind = CoachActionKind.values.asNameMap()[m[1]!];
      final value = m[2]!.trim();
      if (kind != null && value.isNotEmpty) {
        final action = CoachAction(kind, value);
        if (!actions.contains(action)) actions.add(action);
      }
      return '';
    });
    // A tag that has only half arrived must not flash on screen.
    final open = body.lastIndexOf('[[');
    if (open >= 0 && !body.substring(open).contains(']]')) {
      body = body.substring(0, open);
    } else if (body.endsWith('[')) {
      body = body.substring(0, body.length - 1);
    }
    return CoachText(body.trimRight(), actions);
  }
}

// ---------------------------------------------------------------- formatting

enum CoachBlockKind { paragraph, heading, bullet, numbered }

/// A stretch of text that is either bold or not.
typedef CoachSpan = ({String text, bool bold});

class CoachBlock {
  const CoachBlock(this.kind, this.spans, {this.marker = ''});

  final CoachBlockKind kind;
  final List<CoachSpan> spans;

  /// "1." for a numbered item.
  final String marker;

  /// The small part of Markdown a coach needs: paragraphs, headings, lists and
  /// bold. Anything else shows as typed.
  static List<CoachBlock> parse(String text) {
    final out = <CoachBlock>[];
    final para = <String>[];
    void flush() {
      if (para.isEmpty) return;
      out.add(CoachBlock(CoachBlockKind.paragraph, _spans(para.join('\n'))));
      para.clear();
    }

    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) {
        flush();
      } else if (RegExp(r'^#{1,6}\s+(.*)').firstMatch(line) case final m?) {
        flush();
        out.add(CoachBlock(CoachBlockKind.heading, _spans(m[1]!)));
      } else if (RegExp(r'^[-*•]\s+(.*)').firstMatch(line) case final m?) {
        flush();
        out.add(CoachBlock(CoachBlockKind.bullet, _spans(m[1]!)));
      } else if (RegExp(r'^(\d{1,2}[.)])\s+(.*)').firstMatch(line) case final m?) {
        flush();
        out.add(CoachBlock(CoachBlockKind.numbered, _spans(m[2]!), marker: m[1]!));
      } else {
        para.add(line);
      }
    }
    flush();
    return out;
  }

  static List<CoachSpan> _spans(String s) {
    final parts = s.split('**');
    // An odd marker is still being typed: show what there is, unstyled.
    final closed = parts.length.isOdd;
    return [
      for (final (i, t) in parts.indexed)
        if (t.isNotEmpty) (text: t, bold: i.isOdd && (closed || i < parts.length - 1)),
    ];
  }

  String get plain => spans.map((s) => s.text).join();
}
