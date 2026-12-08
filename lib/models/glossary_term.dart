/// Data model for an animation lip-sync terminology entry in the Glossary.
class GlossaryTerm {
  final String term;
  final String definition;
  final String example;

  const GlossaryTerm({
    required this.term,
    required this.definition,
    this.example = '',
  });
}
