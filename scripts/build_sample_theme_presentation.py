#!/usr/bin/env python3
from __future__ import annotations

import shutil
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageOps

PPTX_DEPS = Path("/tmp/pptxdeps")
if str(PPTX_DEPS) not in sys.path:
    sys.path.insert(0, str(PPTX_DEPS))

from pptx import Presentation
from pptx.util import Emu


ROOT = Path(__file__).resolve().parents[1]
SAMPLE_PPTX = Path("/Users/harishanambihaipahan/Downloads/taekwondo_scoring_system.pptx")
OUT_DIR = ROOT / "docs" / "presentations"
OUT_PPTX = OUT_DIR / "taekwondo_scoring_system_theme_polished.pptx"
DIAGRAM_DIR = ROOT / "docs" / "architecture" / "professional_diagrams"

SLIDE_IMAGE_MAP = {
    3: "01_high_level_architecture.png",
    4: "02_low_level_architecture.png",
    5: "03_high_level_process.png",
    6: "04_low_level_process.png",
    7: "05_aws_services_only.png",
    8: "06_component_firebase_platform.png",
    9: "07_component_capture_nodes.png",
    10: "08_component_realtime_api.png",
    11: "09_component_minor_async_pipeline.png",
    12: "10_component_final_aggregator.png",
}

EMU_PER_PIXEL = 9525
PADDING = Emu(109728)  # 0.12 in


def crop_diagram(src: Path, dest: Path, width_emu: int, height_emu: int) -> None:
    with Image.open(src) as image:
        image = image.convert("RGB")
        w, h = image.size

        left = int(w * 0.01)
        right = int(w * 0.99)
        top = int(h * 0.11)
        bottom = int(h * 0.96)
        cropped = image.crop((left, top, right, bottom))

        target_w = max(100, round(width_emu / EMU_PER_PIXEL))
        target_h = max(100, round(height_emu / EMU_PER_PIXEL))
        fitted = ImageOps.contain(cropped, (target_w, target_h), method=Image.Resampling.LANCZOS)

        canvas = Image.new("RGB", (target_w, target_h), "#F8FAFC")
        x = (target_w - fitted.width) // 2
        y = (target_h - fitted.height) // 2
        canvas.paste(fitted, (x, y))
        canvas.save(dest, quality=95)


def find_placeholder_shape(slide):
    for shape in slide.shapes:
        text = getattr(shape, "text", "").strip()
        if "Insert diagram image" in text:
            return shape
    return None


def find_container_for_placeholder(slide, placeholder):
    if placeholder is None:
        return None

    px1 = placeholder.left
    py1 = placeholder.top
    px2 = placeholder.left + placeholder.width
    py2 = placeholder.top + placeholder.height

    candidates = []
    for shape in slide.shapes:
        if shape == placeholder:
            continue
        if shape.left <= px1 and shape.top <= py1 and shape.left + shape.width >= px2 and shape.top + shape.height >= py2:
            area = shape.width * shape.height
            candidates.append((area, shape))

    return min(candidates, key=lambda item: item[0])[1] if candidates else None


def remove_shape(shape) -> None:
    element = shape._element
    element.getparent().remove(element)


def build_presentation() -> Path:
    if not SAMPLE_PPTX.exists():
        raise FileNotFoundError(f"Sample presentation not found: {SAMPLE_PPTX}")

    for filename in SLIDE_IMAGE_MAP.values():
        path = DIAGRAM_DIR / filename
        if not path.exists():
            raise FileNotFoundError(f"Missing diagram image: {path}")

    OUT_DIR.mkdir(parents=True, exist_ok=True)

    working_copy = OUT_DIR / "_working_copy_sample_theme.pptx"
    shutil.copy2(SAMPLE_PPTX, working_copy)
    prs = Presentation(str(working_copy))

    with tempfile.TemporaryDirectory(prefix="pptx_slide_imgs_") as tmpdir:
        temp_dir = Path(tmpdir)

        for slide_number, image_name in SLIDE_IMAGE_MAP.items():
            slide = prs.slides[slide_number - 1]
            placeholder = find_placeholder_shape(slide)
            if placeholder is None:
                continue

            container = find_container_for_placeholder(slide, placeholder)
            if container is None:
                continue

            image_left = container.left + PADDING
            image_top = container.top + PADDING
            image_width = max(1000, container.width - 2 * PADDING)
            image_height = max(1000, container.height - 2 * PADDING)

            temp_image = temp_dir / f"slide_{slide_number:02d}.png"
            crop_diagram(DIAGRAM_DIR / image_name, temp_image, image_width, image_height)

            slide.shapes.add_picture(str(temp_image), image_left, image_top, width=image_width, height=image_height)
            remove_shape(placeholder)

    prs.save(str(OUT_PPTX))
    if working_copy.exists():
        working_copy.unlink()
    return OUT_PPTX


def main() -> None:
    output = build_presentation()
    print(output)


if __name__ == "__main__":
    main()
