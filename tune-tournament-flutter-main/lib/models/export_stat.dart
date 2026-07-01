import 'package:json_annotation/json_annotation.dart';

part 'export_stat.g.dart';

@JsonSerializable()
class ExportStat {
  @JsonKey(name: 'total_exports')
  final int totalExports;
  @JsonKey(name: 'recent_activity')
  final List<String> recentActivity;

  ExportStat({
    required this.totalExports,
    required this.recentActivity,
  });

  factory ExportStat.fromJson(Map<String, dynamic> json) => _$ExportStatFromJson(json);
  Map<String, dynamic> toJson() => _$ExportStatToJson(this);
}
