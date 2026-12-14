import 'dart:math' as math;

import '../data/game_catalog.dart';
import '../models/product.dart';
import '../models/user_preferences.dart';
import 'smart_builder_service.dart';

enum GameResolution {
  fhd('1080p', 1),
  qhd('1440p', 3),
  uhd('4K', 5);

  const GameResolution(this.label, this.gpuTierBonus);
  final String label;

  /// Extra GPU tiers needed above the game's official recommendation.
  final int gpuTierBonus;
}

enum GameQuality {
  medium('Medium', 0),
  high('High', 1),
  ultra('Ultra', 2);

  const GameQuality(this.label, this.gpuTierBonus);
  final String label;
  final int gpuTierBonus;
}

/// Hardware targets derived from the selected games, plus the build.
class GamePlan {
  const GamePlan({
    required this.minCpuTier,
    required this.minGpuTier,
    required this.minRamGb,
    required this.limitedByCatalog,
    required this.result,
    required this.drivers,
  });

  final int minCpuTier;
  final int minGpuTier;
  final int minRamGb;

  /// True when the estimated need is above the strongest GPU in the catalog.
  final bool limitedByCatalog;
  final BuilderResult result;

  /// Which game set each minimum ("Cyberpunk 2077 sets the GPU target").
  final Map<String, String> drivers;
}

/// Turns official game requirements into minimum part tiers and runs the
/// Smart Builder with them.
///
/// GPU target = highest official recommended GPU tier among the games
///              + resolution bonus (1080p +1, 1440p +3, 4K +5)
///              + quality bonus (medium 0, high +1, ultra +2)
/// CPU target = highest recommended CPU tier + 1 (minimum 3)
/// RAM target = highest recommended RAM, at least 16 GB.
class GameBuilderService {
  const GameBuilderService({this.builder = const SmartBuilderService()});

  final SmartBuilderService builder;

  GamePlan plan({
    required List<GameInfo> games,
    required GameResolution resolution,
    required GameQuality quality,
    required double budget,
    required List<Product> catalog,
  }) {
    assert(games.isNotEmpty);
    final gpuGame = games.reduce((a, b) => a.target.gpuTier >= b.target.gpuTier ? a : b);
    final cpuGame = games.reduce((a, b) => a.target.cpuTier >= b.target.cpuTier ? a : b);
    final ramGame = games.reduce((a, b) => a.target.ramGb >= b.target.ramGb ? a : b);

    final maxCatalogGpu = catalog
        .where((p) => p.category == ComponentCategory.gpu)
        .fold<int>(0, (m, p) => math.max(m, p.tier));
    final wantedGpu = gpuGame.target.gpuTier + resolution.gpuTierBonus + quality.gpuTierBonus;
    final gpuTier = math.min(wantedGpu, maxCatalogGpu);
    final cpuTier = math.max(3, cpuGame.target.cpuTier + 1);
    final ram = math.max(16, ramGame.target.ramGb);

    final prefs = UserPreferences(
      budget: budget,
      purpose: BuildPurpose.gaming,
      minCpuTier: cpuTier,
      minGpuTier: gpuTier,
      minRamGb: ram,
    );
    return GamePlan(
      minCpuTier: cpuTier,
      minGpuTier: gpuTier,
      minRamGb: ram,
      limitedByCatalog: wantedGpu > maxCatalogGpu,
      result: builder.generate(catalog, prefs),
      drivers: {'GPU': gpuGame.title, 'CPU': cpuGame.title, 'RAM': ramGame.title},
    );
  }
}
