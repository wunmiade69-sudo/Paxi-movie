class OpenMovie {
  const OpenMovie({
    required this.title,
    required this.year,
    required this.runtimeMinutes,
    required this.description,
    required this.licenseName,
    required this.attribution,
    required this.projectUrl,
    required this.licenseUrl,
  });

  final String title;
  final int year;
  final int runtimeMinutes;
  final String description;
  final String licenseName;
  final String attribution;
  final String projectUrl;
  final String licenseUrl;
}
