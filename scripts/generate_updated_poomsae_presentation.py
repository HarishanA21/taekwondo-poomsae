from __future__ import annotations

import sys
from pathlib import Path

try:
    from pptx import Presentation
    from pptx.dml.color import RGBColor
    from pptx.enum.shapes import MSO_AUTO_SHAPE_TYPE as SHAPE
    from pptx.enum.text import PP_ALIGN
    from pptx.util import Inches, Pt
except ModuleNotFoundError:
    # Fallback path used in this workspace session.
    sys.path.insert(0, "/tmp/pptx_lib")
    from pptx import Presentation
    from pptx.dml.color import RGBColor
    from pptx.enum.shapes import MSO_AUTO_SHAPE_TYPE as SHAPE
    from pptx.enum.text import PP_ALIGN
    from pptx.util import Inches, Pt


# ---------- Theme ----------
BG_LIGHT = RGBColor(247, 250, 252)
NAVY = RGBColor(20, 46, 89)
BLUE = RGBColor(38, 122, 186)
TEAL = RGBColor(0, 150, 136)
ORANGE = RGBColor(245, 158, 11)
RED = RGBColor(220, 38, 38)
GREEN = RGBColor(22, 163, 74)
DARK = RGBColor(40, 44, 52)
GRAY = RGBColor(99, 102, 110)
WHITE = RGBColor(255, 255, 255)


def set_slide_bg(slide, color=BG_LIGHT):
    fill = slide.background.fill
    fill.solid()
    fill.fore_color.rgb = color


def add_title(slide, text: str, subtitle: str | None = None):
    title = slide.shapes.add_textbox(Inches(0.6), Inches(0.4), Inches(12.2), Inches(1.0))
    tf = title.text_frame
    tf.clear()
    p = tf.paragraphs[0]
    p.text = text
    p.font.size = Pt(40)
    p.font.bold = True
    p.font.color.rgb = NAVY

    if subtitle:
        st = slide.shapes.add_textbox(Inches(0.6), Inches(1.35), Inches(12.2), Inches(0.6))
        stf = st.text_frame
        stf.clear()
        sp = stf.paragraphs[0]
        sp.text = subtitle
        sp.font.size = Pt(19)
        sp.font.color.rgb = GRAY


def add_footer_bar(slide):
    bar = slide.shapes.add_shape(SHAPE.RECTANGLE, Inches(0), Inches(7.15), Inches(13.333), Inches(0.35))
    bar.fill.solid()
    bar.fill.fore_color.rgb = NAVY
    bar.line.fill.background()


def add_center_text(slide, text: str, top: float, size=16, color=DARK, bold=False):
    box = slide.shapes.add_textbox(Inches(0.7), Inches(top), Inches(12.0), Inches(0.6))
    tf = box.text_frame
    tf.clear()
    p = tf.paragraphs[0]
    p.text = text
    p.alignment = PP_ALIGN.CENTER
    p.font.size = Pt(size)
    p.font.bold = bold
    p.font.color.rgb = color


def add_round_box(slide, left, top, width, height, text, fill_rgb, font_rgb=WHITE, font_size=15, bold=True):
    shape = slide.shapes.add_shape(SHAPE.ROUNDED_RECTANGLE, Inches(left), Inches(top), Inches(width), Inches(height))
    shape.fill.solid()
    shape.fill.fore_color.rgb = fill_rgb
    shape.line.color.rgb = fill_rgb

    tf = shape.text_frame
    tf.clear()
    p = tf.paragraphs[0]
    p.text = text
    p.alignment = PP_ALIGN.CENTER
    p.font.size = Pt(font_size)
    p.font.bold = bold
    p.font.color.rgb = font_rgb
    return shape


def add_rect(slide, left, top, width, height, text, fill_rgb, line_rgb=None, font_rgb=DARK, font_size=14, bold=False):
    shape = slide.shapes.add_shape(SHAPE.RECTANGLE, Inches(left), Inches(top), Inches(width), Inches(height))
    shape.fill.solid()
    shape.fill.fore_color.rgb = fill_rgb
    if line_rgb is None:
        line_rgb = fill_rgb
    shape.line.color.rgb = line_rgb

    tf = shape.text_frame
    tf.clear()
    p = tf.paragraphs[0]
    p.text = text
    p.alignment = PP_ALIGN.CENTER
    p.font.size = Pt(font_size)
    p.font.bold = bold
    p.font.color.rgb = font_rgb
    return shape


def add_arrow_right(slide, left, top, width, height, color=BLUE):
    shape = slide.shapes.add_shape(SHAPE.RIGHT_ARROW, Inches(left), Inches(top), Inches(width), Inches(height))
    shape.fill.solid()
    shape.fill.fore_color.rgb = color
    shape.line.color.rgb = color
    return shape


def build_slide_1(prs):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    set_slide_bg(slide)

    # Header accent
    header_band = slide.shapes.add_shape(SHAPE.RECTANGLE, Inches(0), Inches(0), Inches(13.333), Inches(1.1))
    header_band.fill.solid()
    header_band.fill.fore_color.rgb = NAVY
    header_band.line.fill.background()

    header_text = slide.shapes.add_textbox(Inches(0.8), Inches(0.25), Inches(12.0), Inches(0.6))
    htf = header_text.text_frame
    htf.clear()
    hp = htf.paragraphs[0]
    hp.text = "Taekwondo Poomsae Scoring System"
    hp.font.size = Pt(34)
    hp.font.bold = True
    hp.font.color.rgb = WHITE
    hp.alignment = PP_ALIGN.CENTER

    add_center_text(
        slide,
        "From Traditional Judge Scoring to AI-Assisted Performance Evaluation",
        top=2.1,
        size=24,
        color=NAVY,
        bold=True,
    )

    sub = slide.shapes.add_textbox(Inches(1.2), Inches(3.05), Inches(11), Inches(1.1))
    stf = sub.text_frame
    stf.clear()
    p = stf.paragraphs[0]
    p.text = "Project Introduction"
    p.font.size = Pt(28)
    p.font.bold = True
    p.font.color.rgb = BLUE
    p.alignment = PP_ALIGN.CENTER

    p2 = stf.add_paragraph()
    p2.text = "Automating performance scoring while preserving judge accuracy scoring"
    p2.font.size = Pt(19)
    p2.font.color.rgb = GRAY
    p2.alignment = PP_ALIGN.CENTER

    # Decorative cards
    add_round_box(slide, 1.2, 4.6, 3.6, 1.25, "Accuracy\n(Sequence Correctness)", BLUE, font_size=16)
    add_round_box(slide, 4.95, 4.6, 3.45, 1.25, "Performance\n(AI-Assisted)", TEAL, font_size=16)
    add_round_box(slide, 8.55, 4.6, 3.55, 1.25, "Fairer & Faster\nScoring", ORANGE, font_size=16)

    add_footer_bar(slide)


def build_slide_2(prs):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    set_slide_bg(slide)
    add_title(
        slide,
        "Poomsae Basics: Movements, Stances, and Mistake Types",
        "Understanding what counts as a major vs minor error",
    )

    # Left section: Intro to poomsae and stances
    left_panel = add_rect(
        slide,
        0.6,
        2.0,
        4.05,
        4.7,
        "",
        fill_rgb=WHITE,
        line_rgb=RGBColor(222, 226, 230),
    )
    left_panel.line.width = Pt(1.5)

    left_hdr = slide.shapes.add_textbox(Inches(0.85), Inches(2.2), Inches(3.5), Inches(0.5))
    ltf = left_hdr.text_frame
    ltf.clear()
    lp = ltf.paragraphs[0]
    lp.text = "Poomsae & Stances"
    lp.font.size = Pt(19)
    lp.font.bold = True
    lp.font.color.rgb = NAVY

    bullets = slide.shapes.add_textbox(Inches(0.9), Inches(2.85), Inches(3.55), Inches(3.6))
    btf = bullets.text_frame
    btf.clear()

    lines = [
        "Poomsae: a predefined sequence of offense and defense movements.",
        "Stances define balance, distance, and body alignment during each action.",
        "Correct stance + correct order = accurate poomsae execution.",
    ]

    for i, text in enumerate(lines):
        p = btf.paragraphs[0] if i == 0 else btf.add_paragraph()
        p.text = f"• {text}"
        p.font.size = Pt(14)
        p.font.color.rgb = DARK
        p.space_after = Pt(10)

    # Right section split into major/minor with clear visual cards
    major_card = add_rect(
        slide,
        4.95,
        2.0,
        3.95,
        4.7,
        "",
        fill_rgb=RGBColor(254, 242, 242),
        line_rgb=RGBColor(248, 113, 113),
    )
    major_card.line.width = Pt(1.5)

    minor_card = add_rect(
        slide,
        9.05,
        2.0,
        3.7,
        4.7,
        "",
        fill_rgb=RGBColor(240, 253, 244),
        line_rgb=RGBColor(74, 222, 128),
    )
    minor_card.line.width = Pt(1.5)

    # Major mistake title and description
    major_title = slide.shapes.add_textbox(Inches(5.15), Inches(2.18), Inches(3.5), Inches(0.45))
    mtf = major_title.text_frame
    mtf.clear()
    mp = mtf.paragraphs[0]
    mp.text = "Major Mistake"
    mp.font.size = Pt(19)
    mp.font.bold = True
    mp.font.color.rgb = RED

    major_desc = slide.shapes.add_textbox(Inches(5.15), Inches(2.65), Inches(3.5), Inches(1.0))
    mdtf = major_desc.text_frame
    mdtf.clear()
    mdp = mdtf.paragraphs[0]
    mdp.text = "Wrong movement order\nor incorrect sequence action"
    mdp.font.size = Pt(13)
    mdp.font.color.rgb = DARK

    # Sequence visual (correct vs wrong)
    add_round_box(slide, 5.2, 3.55, 0.8, 0.45, "A", BLUE, font_size=14)
    add_arrow_right(slide, 6.03, 3.62, 0.35, 0.25, color=GRAY)
    add_round_box(slide, 6.38, 3.55, 0.8, 0.45, "C", RED, font_size=14)
    add_arrow_right(slide, 7.21, 3.62, 0.35, 0.25, color=GRAY)
    add_round_box(slide, 7.56, 3.55, 0.8, 0.45, "B", BLUE, font_size=14)

    wrong_lbl = slide.shapes.add_textbox(Inches(5.2), Inches(4.08), Inches(3.2), Inches(0.45))
    wtf = wrong_lbl.text_frame
    wtf.clear()
    wp = wtf.paragraphs[0]
    wp.text = "Expected: A -> B -> C"
    wp.font.size = Pt(12)
    wp.font.color.rgb = GRAY

    penalty = slide.shapes.add_textbox(Inches(5.2), Inches(4.55), Inches(3.2), Inches(1.6))
    ptf = penalty.text_frame
    ptf.clear()
    p1 = ptf.paragraphs[0]
    p1.text = "High Impact"
    p1.font.size = Pt(13)
    p1.font.bold = True
    p1.font.color.rgb = RED
    p2 = ptf.add_paragraph()
    p2.text = "Sequence is incorrect, so the core meaning of the poomsae is affected."
    p2.font.size = Pt(12)
    p2.font.color.rgb = DARK

    # Minor mistake title and description
    minor_title = slide.shapes.add_textbox(Inches(9.25), Inches(2.18), Inches(3.25), Inches(0.45))
    mitf = minor_title.text_frame
    mitf.clear()
    mip = mitf.paragraphs[0]
    mip.text = "Minor Mistake"
    mip.font.size = Pt(19)
    mip.font.bold = True
    mip.font.color.rgb = GREEN

    minor_desc = slide.shapes.add_textbox(Inches(9.25), Inches(2.65), Inches(3.2), Inches(1.0))
    mndtf = minor_desc.text_frame
    mndtf.clear()
    mndp = mndtf.paragraphs[0]
    mndp.text = "Sequence is correct,\nbut small posture/placement errors"
    mndp.font.size = Pt(13)
    mndp.font.color.rgb = DARK

    # Body alignment visual
    body_box = add_rect(
        slide,
        9.3,
        3.55,
        3.18,
        1.2,
        "Arms +/- small angle\nLeg distance +/- few cm\nBody lean +/- slight offset",
        fill_rgb=WHITE,
        line_rgb=RGBColor(187, 247, 208),
        font_rgb=DARK,
        font_size=12,
    )

    minor_impact = slide.shapes.add_textbox(Inches(9.25), Inches(4.95), Inches(3.3), Inches(1.5))
    mit = minor_impact.text_frame
    mit.clear()
    mip1 = mit.paragraphs[0]
    mip1.text = "Lower Impact"
    mip1.font.size = Pt(13)
    mip1.font.bold = True
    mip1.font.color.rgb = GREEN
    mip2 = mit.add_paragraph()
    mip2.text = "Movement order stays correct; only precision and form are slightly reduced."
    mip2.font.size = Pt(12)
    mip2.font.color.rgb = DARK

    add_footer_bar(slide)


def build_slide_3(prs):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    set_slide_bg(slide)
    add_title(
        slide,
        "Current Poomsae Scoring vs Our Proposed Method",
        "System architecture comparison",
    )

    # Section headings
    add_round_box(slide, 0.8, 1.9, 5.8, 0.55, "Current System", NAVY, font_size=17)
    add_round_box(slide, 6.75, 1.9, 5.8, 0.55, "New Method (Our Idea)", TEAL, font_size=17)

    # Left pipeline (current)
    add_round_box(slide, 1.0, 2.85, 1.9, 0.8, "Athlete\nPerforms", BLUE, font_size=13)
    add_arrow_right(slide, 2.98, 3.08, 0.55, 0.33, color=GRAY)
    add_round_box(slide, 3.55, 2.85, 1.9, 0.8, "Judges\nObserve", BLUE, font_size=13)
    add_arrow_right(slide, 5.53, 3.08, 0.55, 0.33, color=GRAY)
    add_round_box(slide, 6.1, 2.85, 0.42, 0.8, "", WHITE, font_size=1)  # spacer edge

    current_notes = add_rect(
        slide,
        1.0,
        4.0,
        5.6,
        2.2,
        "Judges manually score:\n• Accuracy and performance together\n• Subject to variability and fatigue\n• Slower consolidation under pressure",
        fill_rgb=WHITE,
        line_rgb=RGBColor(203, 213, 225),
        font_size=13,
    )

    # Right pipeline (new)
    add_round_box(slide, 6.95, 2.85, 1.85, 0.8, "Athlete\nPerforms", TEAL, font_size=13)
    add_arrow_right(slide, 8.86, 3.08, 0.55, 0.33, color=GRAY)
    add_round_box(slide, 9.42, 2.85, 1.85, 0.8, "Judges\nAccuracy", ORANGE, font_size=13)
    add_arrow_right(slide, 11.33, 3.08, 0.45, 0.33, color=GRAY)
    add_round_box(slide, 11.78, 2.85, 0.75, 0.8, "AI\nPerf", GREEN, font_size=13)

    new_notes = add_rect(
        slide,
        6.95,
        4.0,
        5.6,
        2.2,
        "Hybrid scoring:\n• Judges keep technical oversight\n• AI computes performance score consistently\n• Faster, fairer, and more scalable",
        fill_rgb=WHITE,
        line_rgb=RGBColor(134, 239, 172),
        font_size=13,
    )

    add_footer_bar(slide)


def build_slide_4(prs):
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    set_slide_bg(slide)
    add_title(
        slide,
        "Scoring System Overview (Total = 10 Points)",
        "Current setup and proposed AI-assisted scoring split",
    )

    # Infrastructure row
    infra = add_rect(
        slide,
        0.75,
        1.95,
        11.85,
        1.0,
        "Competition Setup: 1 Web App (Main Controller) + 4/5 Judge Mobiles (Scoring App)",
        fill_rgb=WHITE,
        line_rgb=RGBColor(191, 219, 254),
        font_rgb=NAVY,
        font_size=15,
        bold=True,
    )

    # Split panels
    current_panel = add_rect(
        slide,
        0.75,
        3.2,
        5.7,
        3.4,
        "",
        fill_rgb=RGBColor(239, 246, 255),
        line_rgb=RGBColor(147, 197, 253),
    )
    new_panel = add_rect(
        slide,
        6.85,
        3.2,
        5.75,
        3.4,
        "",
        fill_rgb=RGBColor(240, 253, 244),
        line_rgb=RGBColor(134, 239, 172),
    )

    # Current overview text
    cur_t = slide.shapes.add_textbox(Inches(1.0), Inches(3.45), Inches(5.2), Inches(3.0))
    ctf = cur_t.text_frame
    ctf.clear()
    cp0 = ctf.paragraphs[0]
    cp0.text = "Current Scoring System"
    cp0.font.size = Pt(20)
    cp0.font.bold = True
    cp0.font.color.rgb = NAVY

    for line in [
        "• Total score per athlete = 10 points",
        "• Judges provide all scoring components",
        "• Performance judgement can vary between panels",
    ]:
        p = ctf.add_paragraph()
        p.text = line
        p.font.size = Pt(14)
        p.font.color.rgb = DARK
        p.space_after = Pt(6)

    # New method overview text
    new_t = slide.shapes.add_textbox(Inches(7.1), Inches(3.45), Inches(5.25), Inches(1.0))
    ntf = new_t.text_frame
    ntf.clear()
    np0 = ntf.paragraphs[0]
    np0.text = "Our New Method"
    np0.font.size = Pt(20)
    np0.font.bold = True
    np0.font.color.rgb = TEAL

    split_bar = add_rect(
        slide,
        7.1,
        4.1,
        5.15,
        0.75,
        "10 Points = 6 (Judges) + 4 (AI Performance)",
        fill_rgb=TEAL,
        line_rgb=TEAL,
        font_rgb=WHITE,
        font_size=14,
        bold=True,
    )

    # Three 2-point categories
    cat_w = 1.6
    y = 5.05
    add_round_box(slide, 7.1, y, cat_w, 1.2, "Power\n2 pts", ORANGE, font_size=13)
    add_round_box(slide, 8.9, y, cat_w, 1.2, "Accuracy\n2 pts", BLUE, font_size=13)
    add_round_box(slide, 10.7, y, cat_w, 1.2, "Rhythm &\nExpression\n2 pts", GREEN, font_size=12)

    perf_note = slide.shapes.add_textbox(Inches(7.1), Inches(6.35), Inches(5.2), Inches(0.7))
    pntf = perf_note.text_frame
    pntf.clear()
    pnp = pntf.paragraphs[0]
    pnp.text = "AI calculates the 4/10 performance score consistently in real-time."
    pnp.font.size = Pt(12)
    pnp.font.color.rgb = DARK

    add_footer_bar(slide)


def create_presentation(output_path: Path):
    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5)

    build_slide_1(prs)
    build_slide_2(prs)
    build_slide_3(prs)
    build_slide_4(prs)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    prs.save(str(output_path))


if __name__ == "__main__":
    out = Path("/Users/harishanambihaipahan/Downloads/Taekwondo Poomsae Scoring System/docs/Poomsae_Scoring_System_Updated.pptx")
    create_presentation(out)
    print(f"Created: {out}")
