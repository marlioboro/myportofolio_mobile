import 'package:json_annotation/json_annotation.dart';

part 'experience.g.dart';

/// Pengalaman portofolio, disamakan dengan `ExperienceSerializer` di Django
/// (`/api/v1/experiences/`).
///
/// Field yang dihitung atau ditetapkan server (id, label kategori, tanggal
/// mulai, status berlangsung, dan data star) memakai `includeToJson: false`,
/// jadi tidak ikut terkirim saat POST.
@JsonSerializable(fieldRename: FieldRename.snake)
class Experience {
  const Experience({
    required this.title,
    required this.description,
    this.category = 'full-time',
    this.thumbnail = '',
    this.endedAt,
    this.id,
    this.categoryDisplay,
    this.startedAt,
    this.isOngoing = true,
    this.starCount = 0,
    this.isStarred = false,
    this.starredByNames = '',
  });

  factory Experience.fromJson(Map<String, dynamic> json) =>
      _$ExperienceFromJson(json);

  @JsonKey(includeToJson: false)
  final String? id;
  final String title;
  final String description;
  final String category;
  @JsonKey(includeToJson: false)
  final String? categoryDisplay;
  @JsonKey(defaultValue: '')
  final String thumbnail;
  @JsonKey(includeToJson: false)
  final DateTime? startedAt;

  /// `null` berarti masih berlangsung. Tetap dikirim sebagai `null` supaya
  /// server tahu experience ini belum selesai.
  @JsonKey(includeIfNull: true)
  final DateTime? endedAt;
  @JsonKey(includeToJson: false, defaultValue: true)
  final bool isOngoing;
  @JsonKey(includeToJson: false, defaultValue: 0)
  final int starCount;
  @JsonKey(includeToJson: false, defaultValue: false)
  final bool isStarred;
  @JsonKey(includeToJson: false, defaultValue: '')
  final String starredByNames;

  Map<String, dynamic> toJson() => _$ExperienceToJson(this);
}
