// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'platform_export_job.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

PlatformExportJob _$PlatformExportJobFromJson(Map<String, dynamic> json) =>
    PlatformExportJob(
      id: json['id'] as String,
      platform: json['platform'] as String,
      status: json['status'] as String,
      progress: (json['progress'] as num).toDouble(),
      createdAt: json['created_at'] as String,
      errorMessage: json['error_message'] as String?,
    );

Map<String, dynamic> _$PlatformExportJobToJson(PlatformExportJob instance) =>
    <String, dynamic>{
      'id': instance.id,
      'platform': instance.platform,
      'status': instance.status,
      'progress': instance.progress,
      'created_at': instance.createdAt,
      'error_message': instance.errorMessage,
    };
