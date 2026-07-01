// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'export_stat.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExportStat _$ExportStatFromJson(Map<String, dynamic> json) => ExportStat(
  totalExports: (json['total_exports'] as num).toInt(),
  recentActivity: (json['recent_activity'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
);

Map<String, dynamic> _$ExportStatToJson(ExportStat instance) =>
    <String, dynamic>{
      'total_exports': instance.totalExports,
      'recent_activity': instance.recentActivity,
    };
