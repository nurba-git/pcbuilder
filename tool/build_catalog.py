"""Generates the PCBuilder component catalog.

Outputs:
  api/products.json   - the JSON array served by the REST endpoint
  supabase/seed.sql   - optional: the same data as a Supabase/Postgres table

Specifications follow the manufacturers' published data where known.
PRICES ARE DEMONSTRATION VALUES IN KZT, NOT VERIFIED MARKET PRICES.
"tier" is an editorial relative-performance tier (1-10) used only for
ranking inside the app; it is not a benchmark score.

Run:  python tool/build_catalog.py
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent

AM4 = ["A520", "B450", "X470", "B550", "X570"]
AM5_600 = ["A620", "B650", "B650E", "X670", "X670E"]
AM5_800 = ["B840", "B850", "X870", "X870E"]
LGA1700_600 = ["H610", "B660", "H670", "Z690"]
LGA1700_700 = ["B760", "H770", "Z790"]
LGA1851 = ["H810", "B860", "Z890"]

# Real product photos: kaspi.kz listing images of the EXACT model (checked by
# name). Photos belong to their owners and are used only to identify the part.
# Copies are stored in api/images/photos/<id>.jpg|png (downloaded once from the
# URLs below) so the app does not depend on the shop's servers.
KASPI = "https://resources.cdn-kaspi.kz/img/m/p/"
PHOTOS = {
    "cpu_001": "p4b/pa5/26757033.jpg", "cpu_002": "h94/h7a/85518562983966.jpg",
    "cpu_003": "h10/h54/82965705752606.jpg", "cpu_004": "h09/h39/87189972320286.jpg",
    "cpu_005": "p77/pd6/5538796.png", "cpu_006": "h32/h7f/85364040794142.jpg",
    "cpu_007": "haa/h02/64303205875742.jpg", "cpu_008": "pdc/pb8/66350609.jpg",
    "cpu_009": "h86/h30/67854816411678.jpg", "cpu_010": "h3a/hda/85039626354718.jpg",
    "cpu_011": "hba/hcb/84450708684830.jpg", "cpu_012": "pe2/p51/18138438.jpg",
    "gpu_001": "hb7/h3f/85668859904030.jpg", "gpu_002": "p0a/p37/49274186.jpg",
    "gpu_003": "p3c/p37/41570835.jpg", "gpu_004": "pd4/p9a/34374809.jpg",
    "gpu_006": "pf5/p31/23513054.jpg", "gpu_007": "p2a/peb/12953924.jpg",
    "gpu_008": "peb/p01/82870112.png", "gpu_009": "p9f/p76/89546571.jpg",
    "mb_001": "h72/h40/63928091148318.jpg", "mb_002": "hf4/hc8/83746039431198.jpg",
    "mb_003": "h81/h02/67725859880990.jpg", "mb_005": "p0f/pb9/5917296.png",
    "mb_006": "h1d/h78/81091292790814.jpg", "mb_007": "hf8/h1c/68345241534494.jpg",
    "mb_008": "hb0/h1d/68275020038174.jpg", "mb_009": "hd1/hea/64382731452446.jpg",
    "mb_010": "h6c/hc4/79870626660382.jpg",
    "ram_001": "pdd/p78/72818602.jpg", "ram_002": "ha9/h27/64163639001118.jpg",
    "ram_003": "h6f/h4c/65083807170590.jpg", "ram_004": "pfd/p2d/169720772.bin",
    "ram_005": "p75/p3b/13038371.jpg", "ram_006": "h6f/h78/84702691459102.jpg",
    "st_001": "p79/p99/11351141.jpg", "st_002": "p94/p3a/11296044.jpg",
    "st_003": "p77/p9e/197285532.bin", "st_004": "pa5/pe7/69280962.bin",
    "st_005": "hfc/h6d/63910491258910.jpg", "st_006": "h89/hae/63778638331934.jpg",
    "psu_001": "hb2/h73/86060887703582.jpg", "psu_002": "hf3/hcb/63905448886302.jpg",
    "psu_003": "h39/h96/86475192926238.jpg", "psu_004": "p3c/p4c/84093277.jpg",
    "psu_005": "hf5/h87/85528763334686.jpg", "psu_006": "pfc/p4c/67365427.jpg",
    "case_001": "h4b/h4d/86114526658590.jpg", "case_002": "p2c/pc2/44446832.png",
    "case_003": "h0f/h8c/86634787012638.jpg", "case_004": "h35/hd4/64419370696734.jpg",
    "case_005": "h85/h6f/64704958955550.jpg", "case_006": "h9f/h08/63775371886622.jpg",
    "cool_001": "p3f/p61/71873219.jpg", "cool_002": "hc3/he5/83352774836254.jpg",
    "cool_003": "h5b/h37/80939212570654.jpg", "cool_004": "p22/p4d/49377520.jpg",
    "cool_005": "h59/hf7/67346956779550.jpg",
}


# Models kaspi.kz does not sell: photos of the exact model from other sites.
OTHER_PHOTOS = {
    "gpu_005": "https://dlcdnwebimgs.asus.com/files/media/db0e9bff-466c-4943-9a53-153f4d698a6f/v1/img/kv/pd.png",
    "gpu_010": "https://www.kitguru.net/wp-content/uploads/2024/12/arc-b580-featured.jpg",
    "mb_004": "https://media.ldlc.com/r1600/ld/products/00/06/03/41/LD0006034165.jpg",
    "mb_011": "https://media.ldlc.com/r1600/ld/products/00/06/20/04/LD0006200416.jpg",
    "ram_007": "https://assets.corsair.com/image/upload/products/Memory/vengeance-ddr5-blk-config/Gallery/VENGEANCE_DDR5_BLK_01_4up.webp",
    "cool_006": "https://media.ldlc.com/r1600/ld/products/00/05/90/71/LD0005907142_1.jpg",
}


def product(pid, name, category, brand, price, description, specs):
    # Main image: real photo when available, otherwise the drawn illustration
    # (tool/make_product_images.ps1). Relative paths are resolved by the app
    # against the catalog URL. The 2nd carousel page is always the spec card.
    photo = PHOTOS.get(pid)
    local = next((f"images/photos/{pid}.{ext}" for ext in ("jpg", "png")
                  if (ROOT / "api" / "images" / "photos" / f"{pid}.{ext}").exists()), None)
    item = {
        "id": pid,
        "name": name,
        "category": category,
        "brand": brand,
        "price": price,
        "isDemoPrice": True,
        "imageUrl": local or (f"{KASPI}{photo}?format=gallery-medium" if photo else f"images/{pid}.png"),
        "images": [f"images/{pid}_specs.png"],
        "description": description,
        "specifications": specs,
    }
    if photo:
        item["imageCredit"] = f"Photo: kaspi.kz product listing ({KASPI}{photo})"
    elif pid in OTHER_PHOTOS:
        item["imageCredit"] = f"Photo: {OTHER_PHOTOS[pid]}"
    return item

def cpu(pid, name, brand, price, desc, socket, cores, threads, base, boost, tdp, max_power,
        memory, igpu, cooler, chipsets, bios, tier):
    return product(pid, name, "CPU", brand, price, desc, {
        "socket": socket, "cores": cores, "threads": threads, "baseClock": base,
        "boostClock": boost, "tdp": tdp, "maxPower": max_power, "memoryType": memory,
        "integratedGraphics": igpu, "includesCooler": cooler,
        "supportedChipsets": chipsets, "biosUpdateChipsets": bios, "tier": tier,
    })


def gpu(pid, name, brand, chip_brand, price, desc, chipset, vram, length, tdp, rec_psu,
        pins8, uses_16pin, tier):
    connectors = (["16-pin 12V-2x6"] if uses_16pin else []) + ([f"{pins8}x 8-pin PCIe"] if pins8 else [])
    return product(pid, name, "GPU", brand, price, desc, {
        "chipBrand": chip_brand, "chipset": chipset, "vram": vram, "length": length,
        "tdp": tdp, "recommendedPsu": rec_psu, "powerConnectors": connectors or ["None (slot powered)"],
        "pcie8pin": pins8, "uses12vhpwr": uses_16pin, "tier": tier,
    })


def board(pid, name, brand, price, desc, socket, chipset, form, memory, slots, max_mem, m2, sata):
    return product(pid, name, "Motherboard", brand, price, desc, {
        "socket": socket, "chipset": chipset, "formFactor": form, "memoryType": memory,
        "memorySlots": slots, "maxMemory": max_mem, "m2Slots": m2, "sataPorts": sata,
    })


def ram(pid, name, brand, price, memory, capacity, modules, speed, cl):
    desc = f"{capacity} GB {memory} kit ({modules}x{capacity // modules} GB) rated at {speed} MT/s CL{cl}."
    return product(pid, name, "RAM", brand, price, desc, {
        "memoryType": memory, "capacity": capacity, "modules": modules, "speed": speed, "casLatency": cl,
    })


def storage(pid, name, brand, price, kind, interface, capacity, form, read, desc):
    return product(pid, name, "Storage", brand, price, desc, {
        "type": kind, "interface": interface, "capacity": capacity, "formFactor": form, "readSpeed": read,
    })


def psu(pid, name, brand, price, watts, eff, pins8, native16, modular):
    desc = f"{watts} W {eff} ATX power supply" + (" with a native 12V-2x6 connector (ATX 3.x)." if native16 else ".")
    return product(pid, name, "PSU", brand, price, desc, {
        "wattage": watts, "efficiency": eff, "pcie8pin": pins8, "has12vhpwr": native16,
        "modular": modular, "formFactor": "ATX",
    })


def case(pid, name, brand, price, desc, forms, gpu_len, cooler_h, radiator):
    specs = {"supportedFormFactors": forms, "maxCoolerHeight": cooler_h, "maxRadiator": radiator}
    if gpu_len is not None:
        specs["maxGpuLength"] = gpu_len
    return product(pid, name, "Case", brand, price, desc, specs)


def cooler(pid, name, brand, price, desc, kind, sockets, height, rating, radiator=None):
    specs = {"type": kind, "supportedSockets": sockets, "tdpRating": rating}
    if height is not None:
        specs["height"] = height
    if radiator is not None:
        specs["radiatorSize"] = radiator
    return product(pid, name, "Cooler", brand, price, desc, specs)


PRODUCTS = [
    # ---------------------------------------------------------------- CPUs
    cpu("cpu_001", "AMD Ryzen 5 7600", "AMD", 95000,
        "6-core Zen 4 desktop processor for AM5 with integrated Radeon graphics. Ships with the Wraith Stealth cooler.",
        "AM5", 6, 12, 3.8, 5.1, 65, 88, ["DDR5"], True, True, AM5_600 + AM5_800, [], 6),
    cpu("cpu_002", "AMD Ryzen 5 5600", "AMD", 52000,
        "Popular 6-core Zen 3 processor for the AM4 platform. Needs a dedicated graphics card.",
        "AM4", 6, 12, 3.5, 4.4, 65, 76, ["DDR4"], False, True, AM4, [], 4),
    cpu("cpu_003", "AMD Ryzen 7 7800X3D", "AMD", 210000,
        "8-core gaming processor with 3D V-Cache. No cooler included.",
        "AM5", 8, 16, 4.2, 5.0, 120, 162, ["DDR5"], True, False, AM5_600 + AM5_800, [], 9),
    cpu("cpu_004", "AMD Ryzen 7 9700X", "AMD", 165000,
        "8-core Zen 5 processor with high efficiency. No cooler included.",
        "AM5", 8, 16, 3.8, 5.5, 65, 88, ["DDR5"], True, False, AM5_600 + AM5_800, AM5_600, 8),
    cpu("cpu_005", "AMD Ryzen 9 9900X", "AMD", 230000,
        "12-core Zen 5 processor for content creation and heavy multitasking.",
        "AM5", 12, 24, 4.4, 5.6, 120, 162, ["DDR5"], True, False, AM5_600 + AM5_800, AM5_600, 9),
    cpu("cpu_006", "AMD Ryzen 5 8600G", "AMD", 100000,
        "6-core APU with Radeon 760M graphics - a capable PC without a graphics card.",
        "AM5", 6, 12, 4.3, 5.0, 65, 88, ["DDR5"], True, True, AM5_600 + AM5_800, [], 6),
    cpu("cpu_007", "Intel Core i3-12100F", "Intel", 42000,
        "Budget 4-core Alder Lake processor. The F model has no integrated graphics.",
        "LGA1700", 4, 8, 3.3, 4.3, 58, 89, ["DDR4", "DDR5"], False, True, LGA1700_600 + LGA1700_700, [], 3),
    cpu("cpu_008", "Intel Core i5-12400F", "Intel", 60000,
        "6-core processor with excellent price/performance. Needs a graphics card.",
        "LGA1700", 6, 12, 2.5, 4.4, 65, 117, ["DDR4", "DDR5"], False, True, LGA1700_600 + LGA1700_700, [], 5),
    cpu("cpu_009", "Intel Core i5-13400", "Intel", 98000,
        "10-core (6P+4E) processor with Intel UHD 730 graphics and a boxed cooler.",
        "LGA1700", 10, 16, 2.5, 4.6, 65, 148, ["DDR4", "DDR5"], True, True, LGA1700_600 + LGA1700_700, LGA1700_600, 6),
    cpu("cpu_010", "Intel Core i5-14600K", "Intel", 150000,
        "Unlocked 14-core (6P+8E) processor. No cooler included.",
        "LGA1700", 14, 20, 3.5, 5.3, 125, 181, ["DDR4", "DDR5"], True, False, LGA1700_600 + LGA1700_700, LGA1700_600, 8),
    cpu("cpu_011", "Intel Core i7-14700K", "Intel", 210000,
        "Unlocked 20-core (8P+12E) processor for gaming and creative work.",
        "LGA1700", 20, 28, 3.4, 5.6, 125, 253, ["DDR4", "DDR5"], True, False, LGA1700_600 + LGA1700_700, LGA1700_600, 9),
    cpu("cpu_012", "Intel Core Ultra 5 245K", "Intel", 140000,
        "14-core Arrow Lake processor for the new LGA1851 platform, DDR5 only.",
        "LGA1851", 14, 14, 4.2, 5.2, 125, 159, ["DDR5"], True, False, LGA1851, [], 8),

    # ---------------------------------------------------------------- GPUs
    gpu("gpu_001", "MSI GeForce RTX 3050 VENTUS 2X 6G", "MSI", "NVIDIA", 95000,
        "Entry-level RTX card powered by the PCIe slot - no extra power cable needed.",
        "RTX 3050 6GB", 6, 189, 70, 300, 0, False, 2),
    gpu("gpu_002", "ASUS Dual GeForce RTX 5060 8GB OC", "ASUS", "NVIDIA", 170000,
        "Efficient Blackwell 1080p gaming card with 8 GB GDDR7 and DLSS 4.",
        "RTX 5060", 8, 229, 145, 550, 1, False, 5),
    gpu("gpu_003", "Gigabyte GeForce RTX 5060 Ti WINDFORCE OC 8G", "Gigabyte", "NVIDIA", 230000,
        "Strong 1080p/1440p card with a compact dual-fan cooler.",
        "RTX 5060 Ti 8GB", 8, 199, 180, 650, 1, False, 6),
    gpu("gpu_004", "MSI GeForce RTX 5070 VENTUS 2X 12G", "MSI", "NVIDIA", 330000,
        "Blackwell 1440p gaming card with DLSS 4. Uses the 16-pin 12V-2x6 connector.",
        "RTX 5070", 12, 242, 250, 650, 0, True, 7),
    gpu("gpu_005", "ASUS TUF Gaming GeForce RTX 5070 Ti 16GB", "ASUS", "NVIDIA", 480000,
        "High-end 1440p/4K card with 16 GB of GDDR7 memory.",
        "RTX 5070 Ti", 16, 348, 300, 750, 0, True, 8),
    gpu("gpu_006", "MSI GeForce RTX 5080 16G GAMING TRIO OC", "MSI", "NVIDIA", 680000,
        "Enthusiast 4K gaming and creator card.",
        "RTX 5080", 16, 338, 360, 850, 0, True, 9),
    gpu("gpu_007", "Sapphire PULSE Radeon RX 7600 8GB", "Sapphire", "AMD", 140000,
        "Affordable RDNA 3 card for 1080p gaming.",
        "RX 7600", 8, 240, 165, 550, 1, False, 4),
    gpu("gpu_008", "Sapphire PULSE Radeon RX 9060 XT 16GB", "Sapphire", "AMD", 220000,
        "RDNA 4 card with 16 GB VRAM - good for 1080p/1440p and creative apps.",
        "RX 9060 XT 16GB", 16, 240, 182, 550, 1, False, 6),
    gpu("gpu_009", "Sapphire PULSE Radeon RX 9070 XT 16GB", "Sapphire", "AMD", 390000,
        "High-end RDNA 4 card for 1440p and 4K gaming.",
        "RX 9070 XT", 16, 280, 304, 750, 2, False, 8),
    gpu("gpu_010", "Intel Arc B580 Limited Edition 12GB", "Intel", "Intel", 150000,
        "Battlemage card with 12 GB VRAM and strong value for 1080p/1440p.",
        "Arc B580", 12, 272, 190, 600, 1, False, 5),

    # -------------------------------------------------------- Motherboards
    board("mb_001", "ASUS PRIME B550M-A", "ASUS", 55000,
          "Micro-ATX AM4 board with two M.2 slots and DDR4 support.",
          "AM4", "B550", "Micro-ATX", "DDR4", 4, 128, 2, 4),
    board("mb_002", "MSI B650 GAMING PLUS WIFI", "MSI", 95000,
          "Full ATX AM5 board with Wi-Fi 6E and DDR5.",
          "AM5", "B650", "ATX", "DDR5", 4, 192, 2, 4),
    board("mb_003", "Gigabyte B650M DS3H", "Gigabyte", 70000,
          "Value Micro-ATX AM5 board with DDR5.",
          "AM5", "B650", "Micro-ATX", "DDR5", 4, 192, 2, 4),
    board("mb_004", "ASRock A620M-HDV/M.2+", "ASRock", 48000,
          "Entry AM5 board with two DIMM slots - the cheapest way into AM5.",
          "AM5", "A620", "Micro-ATX", "DDR5", 2, 96, 1, 4),
    board("mb_005", "ASUS ROG STRIX X870E-E GAMING WIFI", "ASUS", 230000,
          "Flagship AM5 ATX board with Wi-Fi 7 and five M.2 slots.",
          "AM5", "X870E", "ATX", "DDR5", 4, 256, 5, 4),
    board("mb_006", "ASUS ROG STRIX B650E-I GAMING WIFI", "ASUS", 140000,
          "Compact Mini-ITX AM5 board for small form factor builds.",
          "AM5", "B650E", "Mini-ITX", "DDR5", 2, 96, 2, 2),
    board("mb_007", "Gigabyte B760M DS3H DDR4", "Gigabyte", 55000,
          "Micro-ATX LGA1700 board with four DDR4 slots for lower cost.",
          "LGA1700", "B760", "Micro-ATX", "DDR4", 4, 128, 2, 4),
    board("mb_008", "Gigabyte B760M AORUS ELITE AX", "Gigabyte", 90000,
          "Micro-ATX LGA1700 board with DDR5 and Wi-Fi 6E.",
          "LGA1700", "B760", "Micro-ATX", "DDR5", 4, 192, 2, 4),
    board("mb_009", "ASUS PRIME H610M-K D4", "ASUS", 38000,
          "Budget LGA1700 board with two DDR4 slots.",
          "LGA1700", "H610", "Micro-ATX", "DDR4", 2, 64, 1, 4),
    board("mb_010", "MSI MAG Z790 TOMAHAWK WIFI", "MSI", 150000,
          "Z790 board for unlocked K processors with strong power delivery.",
          "LGA1700", "Z790", "ATX", "DDR5", 4, 192, 4, 7),
    board("mb_011", "MSI PRO B860-P WIFI", "MSI", 85000,
          "ATX board for Intel Core Ultra (LGA1851) processors.",
          "LGA1851", "B860", "ATX", "DDR5", 4, 256, 3, 4),

    # ----------------------------------------------------------------- RAM
    ram("ram_001", "Kingston ValueRAM 8GB DDR4-3200", "Kingston", 11000, "DDR4", 8, 1, 3200, 22),
    ram("ram_002", "Kingston FURY Beast 16GB (2x8GB) DDR4-3200", "Kingston", 22000, "DDR4", 16, 2, 3200, 16),
    ram("ram_003", "Corsair Vengeance LPX 32GB (2x16GB) DDR4-3200", "Corsair", 38000, "DDR4", 32, 2, 3200, 16),
    ram("ram_004", "Kingston FURY Beast 16GB (2x8GB) DDR5-5600", "Kingston", 30000, "DDR5", 16, 2, 5600, 40),
    ram("ram_005", "G.Skill Flare X5 32GB (2x16GB) DDR5-6000", "G.Skill", 50000, "DDR5", 32, 2, 6000, 30),
    ram("ram_006", "Corsair Dominator Platinum RGB 64GB (2x32GB) DDR5-6000", "Corsair", 120000, "DDR5", 64, 2, 6000, 30),
    ram("ram_007", "Corsair Vengeance 64GB (4x16GB) DDR5-5600", "Corsair", 105000, "DDR5", 64, 4, 5600, 36),

    # ------------------------------------------------------------- Storage
    storage("st_001", "Kingston NV3 500GB", "Kingston", 22000, "SSD", "M.2 NVMe", 500, "M.2 2280", 5000,
            "Budget PCIe 4.0 NVMe SSD."),
    storage("st_002", "Kingston NV3 1TB", "Kingston", 32000, "SSD", "M.2 NVMe", 1000, "M.2 2280", 6000,
            "Budget PCIe 4.0 NVMe SSD with 1 TB capacity."),
    storage("st_003", "Samsung 990 EVO Plus 1TB", "Samsung", 48000, "SSD", "M.2 NVMe", 1000, "M.2 2280", 7150,
            "Fast and efficient PCIe 4.0 NVMe SSD."),
    storage("st_004", "Samsung 990 EVO Plus 2TB", "Samsung", 85000, "SSD", "M.2 NVMe", 2000, "M.2 2280", 7250,
            "Fast 2 TB NVMe SSD for games and video projects."),
    storage("st_005", "Crucial BX500 1TB", "Crucial", 30000, "SSD", "SATA", 1000, "2.5\"", 540,
            "Budget 2.5-inch SATA SSD - fits any board with SATA ports."),
    storage("st_006", "Seagate BarraCuda 2TB HDD", "Seagate", 32000, "HDD", "SATA", 2000, "3.5\"", 220,
            "7200 rpm hard drive for bulk storage (much slower than an SSD)."),

    # ---------------------------------------------------------------- PSUs
    psu("psu_001", "Deepcool PF450", "Deepcool", 18000, 450, "80+ Standard", 2, False, False),
    psu("psu_002", "Cooler Master MWE 550 White V2", "Cooler Master", 22000, 550, "80+ White", 2, False, False),
    psu("psu_003", "Corsair CX650", "Corsair", 32000, 650, "80+ Bronze", 2, False, False),
    psu("psu_004", "MSI MAG A750GN PCIE5", "MSI", 46000, 750, "80+ Gold", 2, True, False),
    psu("psu_005", "Seasonic FOCUS GX-850 ATX 3.0", "Seasonic", 70000, 850, "80+ Gold", 4, True, True),
    psu("psu_006", "be quiet! Pure Power 12 1000W", "be quiet!", 80000, 1000, "80+ Gold", 4, True, False),

    # --------------------------------------------------------------- Cases
    case("case_001", "Deepcool CC560 ARGB V2", "Deepcool", 28000,
         "Airflow mid-tower with four pre-installed fans.",
         ["ATX", "Micro-ATX", "Mini-ITX"], 370, 163, 360),
    case("case_002", "NZXT H5 Flow (2024) White", "NZXT", 45000,
         "Clean mid-tower with a mesh front panel.",
         ["ATX", "Micro-ATX", "Mini-ITX"], 365, 165, 360),
    case("case_003", "Lian Li O11 Dynamic EVO RGB", "Lian Li", 75000,
         "Dual-chamber showcase case with excellent radiator support.",
         ["E-ATX", "ATX", "Micro-ATX", "Mini-ITX"], 426, 167, 360),
    case("case_004", "Cooler Master MasterBox Lite 5 ARGB", "Cooler Master", 25000,
         "Budget ATX mid-tower with a tempered glass side panel and ARGB fans.",
         ["ATX", "Micro-ATX", "Mini-ITX"], 380, 160, 240),
    case("case_005", "Cooler Master MasterBox NR200P", "Cooler Master", 45000,
         "Small form factor Mini-ITX case.",
         ["Mini-ITX"], 330, 155, 280),
    case("case_006", "AeroCool Cylon Mini (demo: incomplete specs)", "AeroCool", 18000,
         "Demonstration record with INCOMPLETE specifications: GPU clearance is intentionally missing "
         "to show how PCBuilder reports unknown data instead of claiming compatibility.",
         ["Micro-ATX", "Mini-ITX"], None, 156, 240),

    # ------------------------------------------------------------- Coolers
    cooler("cool_001", "Deepcool AK400 Digital SE", "Deepcool", 20000,
           "Single-tower air cooler with a 120 mm fan and temperature display.",
           "Air", ["AM4", "AM5", "LGA1700", "LGA1851"], 155, 220),
    cooler("cool_002", "Thermalright Peerless Assassin 120 SE", "Thermalright", 18000,
           "Dual-tower air cooler with excellent price/performance.",
           "Air", ["AM4", "AM5", "LGA1700", "LGA1851"], 155, 245),
    cooler("cool_003", "Noctua NH-D15 chromax.black", "Noctua", 65000,
           "Premium dual-tower air cooler in all-black finish.",
           "Air", ["AM4", "AM5", "LGA1700", "LGA1851"], 165, 250),
    cooler("cool_004", "Arctic Liquid Freezer III Pro 360 A-RGB", "Arctic", 60000,
           "360 mm all-in-one liquid cooler for high-power processors.",
           "Liquid", ["AM4", "AM5", "LGA1700", "LGA1851"], None, 300, 360),
    cooler("cool_005", "ID-COOLING SE-224-XTS ARGB", "ID-COOLING", 10000,
           "Budget single-tower cooler with an ARGB fan.",
           "Air", ["AM4", "AM5", "LGA1700", "LGA1200"], 154, 220),
    cooler("cool_006", "Noctua NH-L9i-17xx", "Noctua", 25000,
           "Low-profile cooler for LGA1700 only - suitable for small cases and 65 W CPUs.",
           "Air", ["LGA1700"], 37, 65),
]


def sql_literal(value):
    if value is None:
        return "null"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return str(value)
    if isinstance(value, (dict, list)):
        value = json.dumps(value, ensure_ascii=False)
    return "'" + str(value).replace("'", "''") + "'"


def main():
    ids = [p["id"] for p in PRODUCTS]
    assert len(ids) == len(set(ids)), "duplicate ids"

    api = ROOT / "api" / "products.json"
    api.parent.mkdir(exist_ok=True)
    api.write_text(json.dumps(PRODUCTS, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    rows = []
    for p in PRODUCTS:
        cols = [p["id"], p["name"], p["category"], p["brand"], p["price"], p["imageUrl"],
                p["images"], p["description"], p["specifications"], p["isDemoPrice"]]
        rows.append("  (" + ", ".join(sql_literal(c) for c in cols) + ")")
    sql = (
        "-- PCBuilder catalog for Supabase (generated by tool/build_catalog.py)\n"
        "-- Prices are demonstration values in KZT.\n"
        "create table if not exists public.products (\n"
        "  id text primary key,\n  name text not null,\n  category text not null,\n"
        "  brand text not null,\n  price numeric not null,\n  \"imageUrl\" text,\n"
        "  images jsonb default '[]',\n  description text,\n  specifications jsonb default '{}',\n"
        "  \"isDemoPrice\" boolean default true\n);\n\n"
        "alter table public.products enable row level security;\n"
        "drop policy if exists \"Public read\" on public.products;\n"
        "create policy \"Public read\" on public.products for select using (true);\n\n"
        "insert into public.products (id, name, category, brand, price, \"imageUrl\", images, "
        "description, specifications, \"isDemoPrice\") values\n"
        + ",\n".join(rows)
        + "\non conflict (id) do update set name = excluded.name, price = excluded.price,\n"
        "  specifications = excluded.specifications, description = excluded.description;\n"
    )
    seed = ROOT / "supabase" / "seed.sql"
    seed.parent.mkdir(exist_ok=True)
    seed.write_text(sql, encoding="utf-8")
    print(f"Wrote {len(PRODUCTS)} products to {api} and {seed}")


if __name__ == "__main__":
    main()
