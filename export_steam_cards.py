
import json
import re
import colorsys
import math
from pathlib import Path
from PIL import Image, ImageChops

# ==========================================
# CONFIGURATION
# ==========================================

PROJECT_DIR = Path(__file__).resolve().parent
CARDS_JSON = PROJECT_DIR / "data" / "cards.json"
OUTPUT_DIR = PROJECT_DIR / "Steam_Assets"

EXPORT_SIZE = 200
INCLUDE_SPECIAL_CARDS = False

# Holo settings
HOLO_STRENGTH = 0.75
HOLO_SATURATION = 0.55
HOLO_ANGLE = 35
HOLO_CYCLES = 1.0

SHINE_STRENGTH = 0.00
SHINE_WIDTH = 0.08

# ==========================================
# HOLO EFFECT
# ==========================================

def create_holo_image(image):
    width, height = image.size

    # Preserve the original transparency
    original_alpha = image.getchannel("A")
    base = image.convert("RGB")

    rainbow = Image.new("RGB", (width, height))
    pixels = rainbow.load()

    angle = math.radians(HOLO_ANGLE)
    cos_angle = math.cos(angle)
    sin_angle = math.sin(angle)

    for y in range(height):
        for x in range(width):

            position = (
                x * cos_angle + y * sin_angle
            ) / max(width, height)

            hue = (position * HOLO_CYCLES) % 1.0

            r, g, b = colorsys.hsv_to_rgb(
                hue,
                HOLO_SATURATION,
                1.0
            )

            pixels[x, y] = (
                int(r * 255),
                int(g * 255),
                int(b * 255)
            )

    # Smooth rainbow lighting
    rainbow_screen = ImageChops.screen(base, rainbow)

    holo = Image.blend(
        base,
        rainbow_screen,
        HOLO_STRENGTH
    )

    # Soft diagonal shine
    shine_mask = Image.new("L", (width, height))
    shine_pixels = shine_mask.load()

    for y in range(height):
        for x in range(width):

            position = (
                x * cos_angle + y * sin_angle
            ) / max(width, height)

            distance = position - 0.65

            intensity = math.exp(
                -(distance ** 2) /
                (2 * SHINE_WIDTH ** 2)
            )

            shine_pixels[x, y] = int(
                intensity * SHINE_STRENGTH * 255
            )

    white = Image.new("RGB", (width, height), "white")

    holo = Image.composite(
        white,
        holo,
        shine_mask
    )

    # Restore EXACT original transparency
    holo = holo.convert("RGBA")
    holo.putalpha(original_alpha)

    return holo


def make_square_canvas(image, size):

    scale = min(
        size / image.width,
        size / image.height
    )

    new_width = max(1, round(image.width * scale))
    new_height = max(1, round(image.height * scale))

    image = image.resize(
        (new_width, new_height),
        Image.Resampling.NEAREST
    )

    canvas = Image.new(
        "RGBA",
        (size, size),
        (0, 0, 0, 0)
    )

    x = (size - new_width) // 2
    y = (size - new_height) // 2

    canvas.paste(image, (x, y))

    return canvas


# ==========================================
# EXPORT
# ==========================================

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

if not CARDS_JSON.exists():
    raise FileNotFoundError(
        f"Card definition file not found: {CARDS_JSON}"
    )

with open(CARDS_JSON, "r", encoding="utf-8-sig") as file:
    raw_json = file.read()

# Remove trailing commas outside JSON strings
raw_json = re.sub(
    r'"(?:\\.|[^"\\])*"|,(\s*[}\]])',
    lambda m: m.group(1) if m.group(1) is not None else m.group(0),
    raw_json
)

cards = json.loads(raw_json)

if isinstance(cards, dict):
    cards = cards["cards"]

exported = 0
skipped = 0
failed = 0

for card in cards:

    card_id = card["id"]
    card_name = card.get("name", card_id)

    if (
        not INCLUDE_SPECIAL_CARDS
        and card.get("category") == "special"
    ):
        skipped += 1
        continue

    image_path = card.get("image", "")

    if not image_path:
        print(f"[SKIPPED] {card_name}: No image")
        skipped += 1
        continue

    source = PROJECT_DIR / image_path.removeprefix("res://")

    if source.suffix.lower() not in (
        ".png", ".jpg", ".jpeg", ".webp", ".gif"
    ):
        print(f"[SKIPPED] {card_name}: Unsupported asset")
        skipped += 1
        continue

    if not source.exists():
        print(f"[MISSING] {source}")
        failed += 1
        continue

    try:

        with Image.open(source) as original:

            image = original.convert("RGBA")

            # Extract first frame
            if card.get("animated", False):

                columns = int(card.get("frame_columns", 1))
                rows = int(card.get("frame_rows", 1))

                if columns < 1 or rows < 1:
                    raise ValueError("Invalid frame grid")

                if (
                    image.width % columns != 0
                    or image.height % rows != 0
                ):
                    raise ValueError(
                        "Image dimensions do not match frame grid"
                    )

                frame_width = image.width // columns
                frame_height = image.height // rows

                image = image.crop((
                    0,
                    0,
                    frame_width,
                    frame_height
                ))

            # Normal version
            normal_canvas = make_square_canvas(
                image,
                EXPORT_SIZE
            )

            normal_path = OUTPUT_DIR / f"{card_id}.png"
            normal_canvas.save(normal_path)

            # Holo version
            holo_canvas = create_holo_image(normal_canvas)

            holo_path = OUTPUT_DIR / f"{card_id}_holo.png"
            holo_canvas.save(holo_path)

            print(f"[EXPORTED] {normal_path.name}")
            print(f"[EXPORTED] {holo_path.name}")

            exported += 1

    except Exception as error:

        print(f"[ERROR] {card_name}: {error}")
        failed += 1

print("\n==========================================")
print("DARKESTCARDS - STEAM EXPORT COMPLETE")
print("==========================================")
print(f"Cards exported: {exported}")
print(f"Files created:  {exported * 2}")
print(f"Skipped:        {skipped}")
print(f"Failed:         {failed}")
print(f"Output:         {OUTPUT_DIR}")
