import 'package:json_annotation/json_annotation.dart';

part 'platform_export_job.g.dart';

@JsonSerializable()
class PlatformExportJob {
  final String id;
  final String platform;
  final String status;
  @JsonKey(name: 'progress')
  final double progress;
  @JsonKey(name: 'created_at')
  final String createdAt;
  @JsonKey(name: 'error_message')
  final String? errorMessage;

  PlatformExportJob({
    required this.id,
    required this.platform,
    required this.status,
    required this.progress,
    required this.createdAt,
    this.errorMessage,
  });

  factory PlatformExportJob.fromJson(Map<String, dynamic> json) => _$PlatformExportJobFromJson(json);
  Map<String, dynamic> toJson() => _$PlatformExportJobToJson(this);
}
