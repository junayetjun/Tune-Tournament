// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'export_history.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExportHistory _$ExportHistoryFromJson(Map<String, dynamic> json) =>
    ExportHistory(
      id: (json['id'] as num).toInt(),
      exportType: json['export_type'] as String,
      format: json['format'] as String,
      timestamp: json['timestamp'] as String,
      status: json['status'] as String,
      fileUrl: json['file_url'] as String?,
    );

Map<String, dynamic> _$ExportHistoryToJson(ExportHistory instance) =>
    <String, dynamic>{
      'id': instance.id,
      'export_type': instance.exportType,
      'format': instance.format,
      'timestamp': instance.timestamp,
      'status': instance.status,
      'file_url': instance.fileUrl,
    };
