import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'utils/app_theme.dart';
import 'routing/router.dart';
import 'providers/player_provider.dart';
import 'services/youtube_service.dart';
import 'services/background_fetch_service.dart';
import 'widgets/universal_player_wrapper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  await initAudioService();
  await YouTubeService.instance.init();

  runApp(
    const ProviderScope(
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: UniversalPlayerWrapper(
          child: TournamentApp(),
        ),
      ),
    ),
  );
}
class TournamentApp extends ConsumerWidget {
  const TournamentApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Initialize background fetcher
    ref.read(backgroundFetchProvider);
    
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Tune Tournament',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
