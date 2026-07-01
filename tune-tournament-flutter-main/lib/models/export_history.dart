import 'package:json_annotation/json_annotation.dart';

part 'export_history.g.dart';

@JsonSerializable()
class ExportHistory {
  final int id;
  @JsonKey(name: 'export_type')
  final String exportType;
  final String format;
  final String timestamp;
  final String status;
  @JsonKey(name: 'file_url')
  final String? fileUrl;

  ExportHistory({
    required this.id,
    required this.exportType,
    required this.format,
    required this.timestamp,
    required this.status,
    this.fileUrl,
  });

  factory ExportHistory.fromJson(Map<String, dynamic> json) => _$ExportHistoryFromJson(json);
  Map<String, dynamic> toJson() => _$ExportHistoryToJson(this);
}
