/// Games available in the Game Builder.
///
/// * `minimum` / `recommended` text = the official system requirements as
///   published by the developer on the game's Steam store page.
/// * `cpuTier` / `gpuTier` = PCBuilder's ESTIMATE of where those official
///   parts sit on the app's 1–10 relative tier scale. Used only to choose
///   matching components; never shown as FPS.
class SystemRequirement {
  const SystemRequirement({
    required this.cpu,
    required this.gpu,
    required this.ramGb,
    required this.cpuTier,
    required this.gpuTier,
  });

  final String cpu;
  final String gpu;
  final int ramGb;
  final int cpuTier;
  final int gpuTier;
}

class GameInfo {
  const GameInfo({
    required this.id,
    required this.title,
    required this.genre,
    required this.steamAppId,
    required this.minimum,
    this.recommended,
    this.coverUrl,
  });

  final String id;
  final String title;
  final String genre;
  final int steamAppId;
  final SystemRequirement minimum;

  /// Null when the developer publishes only minimum requirements.
  final SystemRequirement? recommended;
  final String? coverUrl;

  SystemRequirement get target => recommended ?? minimum;

  String get cover => coverUrl ?? 'https://cdn.cloudflare.steamstatic.com/steam/apps/$steamAppId/header.jpg';
  String get storeUrl => 'https://store.steampowered.com/app/$steamAppId/';
}

const List<GameInfo> kGames = [
  GameInfo(
    id: 'cs2',
    title: 'Counter-Strike 2',
    genre: 'Competitive shooter',
    steamAppId: 730,
    minimum: SystemRequirement(
      cpu: '4 hardware CPU threads – Intel Core i5 750 or higher',
      gpu: '1 GB VRAM, DirectX 11 with Shader Model 5.0',
      ramGb: 8,
      cpuTier: 1,
      gpuTier: 0,
    ),
  ),
  GameInfo(
    id: 'dota2',
    title: 'Dota 2',
    genre: 'MOBA',
    steamAppId: 570,
    coverUrl: 'https://cdn.steamstatic.com/steam/apps/570/header.jpg',
    minimum: SystemRequirement(
      cpu: 'Dual core from Intel or AMD at 2.8 GHz',
      gpu: 'NVIDIA GeForce 8600/9600GT, ATI/AMD Radeon HD2600/3600',
      ramGb: 4,
      cpuTier: 1,
      gpuTier: 0,
    ),
  ),
  GameInfo(
    id: 'gta5',
    title: 'Grand Theft Auto V',
    genre: 'Open world',
    steamAppId: 271590,
    minimum: SystemRequirement(
      cpu: 'Intel Core 2 Quad Q6600 / AMD Phenom 9850',
      gpu: 'NVIDIA 9800 GT 1GB / AMD HD 4870 1GB',
      ramGb: 4,
      cpuTier: 1,
      gpuTier: 0,
    ),
    recommended: SystemRequirement(
      cpu: 'Intel Core i5 3470 / AMD X8 FX-8350',
      gpu: 'NVIDIA GTX 660 2GB / AMD HD 7870 2GB',
      ramGb: 8,
      cpuTier: 1,
      gpuTier: 1,
    ),
  ),
  GameInfo(
    id: 'cyberpunk',
    title: 'Cyberpunk 2077',
    genre: 'Action RPG',
    steamAppId: 1091500,
    minimum: SystemRequirement(
      cpu: 'Intel Core i7-6700 / AMD Ryzen 5 1600',
      gpu: 'GeForce GTX 1060 6GB / Radeon RX 580 8GB / Arc A380',
      ramGb: 12,
      cpuTier: 2,
      gpuTier: 1,
    ),
    recommended: SystemRequirement(
      cpu: 'Intel Core i7-12700 / AMD Ryzen 7 7800X3D',
      gpu: 'GeForce RTX 2060 SUPER / Radeon RX 5700 XT / Arc A770',
      ramGb: 16,
      cpuTier: 7,
      gpuTier: 3,
    ),
  ),
  GameInfo(
    id: 'eldenring',
    title: 'Elden Ring',
    genre: 'Action RPG',
    steamAppId: 1245620,
    minimum: SystemRequirement(
      cpu: 'Intel Core i5-8400 / AMD Ryzen 3 3300X',
      gpu: 'NVIDIA GeForce GTX 1060 3GB / AMD Radeon RX 580 4GB',
      ramGb: 12,
      cpuTier: 2,
      gpuTier: 1,
    ),
    recommended: SystemRequirement(
      cpu: 'Intel Core i7-8700K / AMD Ryzen 5 3600X',
      gpu: 'NVIDIA GeForce GTX 1070 8GB / AMD Radeon RX Vega 56 8GB',
      ramGb: 16,
      cpuTier: 3,
      gpuTier: 2,
    ),
  ),
  GameInfo(
    id: 'bg3',
    title: "Baldur's Gate 3",
    genre: 'RPG',
    steamAppId: 1086940,
    minimum: SystemRequirement(
      cpu: 'Intel i5 4690 / AMD FX 8350',
      gpu: 'Nvidia GTX 970 / RX 480 (4GB+ of VRAM)',
      ramGb: 8,
      cpuTier: 1,
      gpuTier: 1,
    ),
    recommended: SystemRequirement(
      cpu: 'Intel i7 8700K / AMD r5 3600',
      gpu: 'Nvidia 2060 Super / RX 5700 XT (8GB+ of VRAM)',
      ramGb: 16,
      cpuTier: 3,
      gpuTier: 3,
    ),
  ),
  GameInfo(
    id: 'rdr2',
    title: 'Red Dead Redemption 2',
    genre: 'Open world',
    steamAppId: 1174180,
    minimum: SystemRequirement(
      cpu: 'Intel Core i5-2500K / AMD FX-6300',
      gpu: 'Nvidia GeForce GTX 770 2GB / AMD Radeon R9 280 3GB',
      ramGb: 8,
      cpuTier: 1,
      gpuTier: 1,
    ),
    recommended: SystemRequirement(
      cpu: 'Intel Core i7-4770K / AMD Ryzen 5 1500X',
      gpu: 'Nvidia GeForce GTX 1060 6GB / AMD Radeon RX 480 4GB',
      ramGb: 12,
      cpuTier: 2,
      gpuTier: 1,
    ),
  ),
  GameInfo(
    id: 'pubg',
    title: 'PUBG: Battlegrounds',
    genre: 'Battle royale',
    steamAppId: 578080,
    minimum: SystemRequirement(
      cpu: 'Intel i5-4430 / AMD FX-6300',
      gpu: 'NVIDIA GeForce GTX 960 2GB / AMD Radeon R7 370 2GB',
      ramGb: 8,
      cpuTier: 1,
      gpuTier: 1,
    ),
    recommended: SystemRequirement(
      cpu: 'Intel Core i5-6600K / AMD Ryzen 5 1600',
      gpu: 'NVIDIA GeForce GTX 1060 3GB / AMD Radeon RX 580 4GB',
      ramGb: 16,
      cpuTier: 2,
      gpuTier: 1,
    ),
  ),
  GameInfo(
    id: 'apex',
    title: 'Apex Legends',
    genre: 'Battle royale',
    steamAppId: 1172470,
    minimum: SystemRequirement(
      cpu: 'Intel Core i3-6300 3.8GHz / AMD FX-4350 4.2 GHz Quad-Core',
      gpu: 'NVIDIA GeForce GT 640 / Radeon HD 7700',
      ramGb: 6,
      cpuTier: 1,
      gpuTier: 0,
    ),
    recommended: SystemRequirement(
      cpu: 'Intel i5 3570K or equivalent',
      gpu: 'Nvidia GeForce GTX 970 / AMD Radeon R9 290',
      ramGb: 8,
      cpuTier: 1,
      gpuTier: 1,
    ),
  ),
  GameInfo(
    id: 'wukong',
    title: 'Black Myth: Wukong',
    genre: 'Action RPG',
    steamAppId: 2358720,
    minimum: SystemRequirement(
      cpu: 'Intel Core i5-8400 / AMD Ryzen 5 1600',
      gpu: 'NVIDIA GeForce GTX 1060 6GB / AMD Radeon RX 580 8GB',
      ramGb: 16,
      cpuTier: 2,
      gpuTier: 1,
    ),
    recommended: SystemRequirement(
      cpu: 'Intel Core i7-9700 / AMD Ryzen 5 5500',
      gpu: 'NVIDIA GeForce RTX 2060 / AMD Radeon RX 5700 XT / INTEL Arc A750',
      ramGb: 16,
      cpuTier: 4,
      gpuTier: 3,
    ),
  ),
];
