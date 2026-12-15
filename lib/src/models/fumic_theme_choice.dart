enum FumicThemeChoice {
  materialDark('Material Dark'),
  original('Original');

  const FumicThemeChoice(this.label);

  final String label;

  static FumicThemeChoice fromJson(Object? value) => values.firstWhere(
    (theme) => theme.name == value,
    orElse: () => materialDark,
  );
}
