import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class ShimmerLoading extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;
  final ShapeBorder? shapeBorder;

  const ShimmerLoading.rectangular({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 8.0,
  }) : shapeBorder = null;

  const ShimmerLoading.circular({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 0,
    this.shapeBorder = const CircleBorder(),
  });

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey[800]!,
      highlightColor: Colors.grey[700]!,
      child: Container(
        width: width,
        height: height,
        decoration: shapeBorder != null 
          ? ShapeDecoration(
              color: Colors.grey[400]!,
              shape: shapeBorder!,
            )
          : BoxDecoration(
              color: Colors.grey[400]!,
              borderRadius: BorderRadius.circular(borderRadius),
            ),
      ),
    );
  }
}

class SongTileShimmer extends StatelessWidget {
  const SongTileShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
      child: Row(
        children: [
          const ShimmerLoading.rectangular(
            width: 60,
            height: 60,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ShimmerLoading.rectangular(height: 16),
                const SizedBox(height: 8),
                ShimmerLoading.rectangular(
                  height: 12,
                  width: MediaQuery.of(context).size.width * 0.4,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
