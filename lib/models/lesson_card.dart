/// Data model for a single educational lesson card in Learn Mode.
class LessonCard {
  final String title;
  final String summary;
  final String content;
  final String animatorTip;

  const LessonCard({
    required this.title,
    required this.content,
    this.summary = '',
    this.animatorTip = '',
  });
}
