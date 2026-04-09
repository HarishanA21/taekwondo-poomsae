#!/usr/bin/env python3
from __future__ import annotations

import importlib.util
import os
import sys
import textwrap
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, Iterable, Sequence, Tuple

os.environ.setdefault("MPLCONFIGDIR", "/tmp/mplconfig")
os.environ.setdefault("XDG_CACHE_HOME", "/tmp")

import matplotlib

matplotlib.use("Agg")

import matplotlib.image as mpimg
import matplotlib.pyplot as plt
from matplotlib.offsetbox import AnnotationBbox, OffsetImage
from matplotlib.patches import FancyArrowPatch, FancyBboxPatch


ROOT = Path(__file__).resolve().parents[1]
BASE_SCRIPT = ROOT / "scripts" / "generate_architecture_diagrams.py"
OUT_DIR = ROOT / "docs" / "architecture" / "professional_diagrams"

BACKGROUND = "#F8FAFC"
CARD_FACE = "#FFFFFF"
TEXT = "#0F172A"
MUTED = "#475569"
LINE = "#334155"
SOFT_LINE = "#94A3B8"


def _load_base_module():
    spec = importlib.util.spec_from_file_location("base_architecture_diagrams", BASE_SCRIPT)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Could not load base diagram generator from {BASE_SCRIPT}")
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


base = _load_base_module()


GROUP_STYLE = {
    "client": {
        "border": "#C8741A",
        "accent": "#E6A24C",
        "fill": "#FFF8F1",
        "panel_fill": "#FFF8F1",
        "panel_border": "#F0D8BA",
        "icon_fill": "#FFF3E4",
    },
    "firebase": {
        "border": "#E66A1A",
        "accent": "#FB923C",
        "fill": "#FFF7ED",
        "panel_fill": "#FFF7F1",
        "panel_border": "#F6D7BC",
        "icon_fill": "#FFF3E4",
    },
    "edge": {
        "border": "#1F8A4D",
        "accent": "#22C55E",
        "fill": "#F3FCF6",
        "panel_fill": "#F3FCF6",
        "panel_border": "#CBECD8",
        "icon_fill": "#E8F8EE",
    },
    "aws": {
        "border": "#3569D8",
        "accent": "#4F86F7",
        "fill": "#F6F9FF",
        "panel_fill": "#F5F8FE",
        "panel_border": "#D7E4F7",
        "icon_fill": "#EEF4FF",
    },
    "storage": {
        "border": "#5D52DC",
        "accent": "#7C72F2",
        "fill": "#F8F7FF",
        "panel_fill": "#F8F7FF",
        "panel_border": "#DDD8FA",
        "icon_fill": "#F1F0FF",
    },
    "process": {
        "border": "#64748B",
        "accent": "#94A3B8",
        "fill": "#FFFFFF",
        "panel_fill": "#F8FAFC",
        "panel_border": "#E2E8F0",
        "icon_fill": "#F1F5F9",
    },
}


@dataclass
class Node:
    key: str
    label: str
    icon: str
    x: float
    y: float
    w: float = 22.0
    h: float = 13.0
    group: str = "process"
    icon_zoom: float = 0.105
    font_size: float = 9.5


@dataclass
class Panel:
    label: str
    x: float
    y: float
    w: float
    h: float
    group: str = "process"


@dataclass
class Edge:
    src: str
    dst: str
    src_side: str = "right"
    dst_side: str = "left"
    waypoints: Sequence[Tuple[float, float]] = field(default_factory=tuple)
    label: str = ""
    label_xy: Tuple[float, float] | None = None
    color: str = LINE
    lw: float = 2.05
    linestyle: str = "solid"
    alpha: float = 0.95


def N(key: str, label: str, icon: str, x: float, y: float, **kwargs) -> Node:
    return Node(key=key, label=label, icon=icon, x=x, y=y, **kwargs)


def P(label: str, x: float, y: float, w: float, h: float, group: str) -> Panel:
    return Panel(label=label, x=x, y=y, w=w, h=h, group=group)


def E(src: str, dst: str, **kwargs) -> Edge:
    return Edge(src=src, dst=dst, **kwargs)


def _style(group: str) -> Dict[str, str]:
    return GROUP_STYLE[group]


def _wrap_label(text: str, width: int) -> str:
    lines = []
    for block in text.splitlines():
        lines.extend(textwrap.wrap(block, width=max(10, width)) or [block])
    return "\n".join(lines)


def _anchor(node: Node, side: str, offset: float = 0.55) -> Tuple[float, float]:
    if side == "left":
        return node.x - node.w / 2.0 - offset, node.y
    if side == "right":
        return node.x + node.w / 2.0 + offset, node.y
    if side == "top":
        return node.x, node.y + node.h / 2.0 + offset
    if side == "bottom":
        return node.x, node.y - node.h / 2.0 - offset
    raise ValueError(f"Unknown side: {side}")


def _draw_panel(ax, panel: Panel) -> None:
    style = _style(panel.group)
    shadow = FancyBboxPatch(
        (panel.x + 0.7, panel.y - 0.7),
        panel.w,
        panel.h,
        boxstyle="round,pad=0.0,rounding_size=3.0",
        linewidth=0,
        facecolor="#CBD5E1",
        alpha=0.10,
        zorder=0,
    )
    ax.add_patch(shadow)

    card = FancyBboxPatch(
        (panel.x, panel.y),
        panel.w,
        panel.h,
        boxstyle="round,pad=0.0,rounding_size=3.0",
        linewidth=1.1,
        edgecolor=style["panel_border"],
        facecolor=style["panel_fill"],
        zorder=1,
    )
    ax.add_patch(card)

    if panel.label:
        header_w = max(22.0, len(panel.label) * 0.62 + 3.2)
        header = FancyBboxPatch(
            (panel.x + 1.4, panel.y + panel.h - 7.2),
            header_w,
            3.6,
            boxstyle="round,pad=0.18,rounding_size=1.3",
            linewidth=0,
            facecolor="#FFFFFF",
            alpha=0.94,
            zorder=7,
        )
        ax.add_patch(header)
        ax.text(
            panel.x + 2.2,
            panel.y + panel.h - 4.6,
            panel.label,
            ha="left",
            va="center",
            fontsize=10.0,
            color=style["border"],
            fontweight="bold",
            zorder=8,
        )


def _draw_node(ax, node: Node, image_cache: Dict[str, object]) -> None:
    style = _style(node.group)
    x0 = node.x - node.w / 2.0
    y0 = node.y - node.h / 2.0

    shadow = FancyBboxPatch(
        (x0 + 0.45, y0 - 0.45),
        node.w,
        node.h,
        boxstyle="round,pad=0.03,rounding_size=2.2",
        linewidth=0,
        facecolor="#CBD5E1",
        alpha=0.16,
        zorder=3,
    )
    ax.add_patch(shadow)

    card = FancyBboxPatch(
        (x0, y0),
        node.w,
        node.h,
        boxstyle="round,pad=0.03,rounding_size=2.2",
        linewidth=1.8,
        edgecolor=style["border"],
        facecolor=CARD_FACE,
        zorder=4,
    )
    ax.add_patch(card)

    accent = FancyBboxPatch(
        (x0 + 0.85, y0 + 1.0),
        0.85,
        node.h - 2.0,
        boxstyle="round,pad=0.0,rounding_size=0.45",
        linewidth=0,
        facecolor=style["accent"],
        zorder=5,
    )
    ax.add_patch(accent)

    dock = FancyBboxPatch(
        (x0 + 2.0, y0 + node.h - 5.3),
        4.4,
        3.9,
        boxstyle="round,pad=0.22,rounding_size=1.1",
        linewidth=0,
        facecolor=style["icon_fill"],
        zorder=5,
    )
    ax.add_patch(dock)

    icon = OffsetImage(image_cache[node.icon], zoom=node.icon_zoom)
    icon_box = AnnotationBbox(
        icon,
        (x0 + 4.2, y0 + node.h - 3.35),
        frameon=False,
        box_alignment=(0.5, 0.5),
        zorder=6,
    )
    ax.add_artist(icon_box)

    text_x = x0 + 7.2
    wrap_width = max(11, int(node.w * 1.10))
    ax.text(
        text_x,
        node.y,
        _wrap_label(node.label, wrap_width),
        ha="left",
        va="center",
        fontsize=node.font_size,
        color=TEXT,
        fontweight="bold",
        zorder=6,
    )


def _draw_edge(ax, node_map: Dict[str, Node], edge: Edge) -> None:
    points = [_anchor(node_map[edge.src], edge.src_side), *edge.waypoints, _anchor(node_map[edge.dst], edge.dst_side)]
    line_kwargs = {
        "color": edge.color,
        "lw": edge.lw,
        "alpha": edge.alpha,
        "solid_capstyle": "round",
        "solid_joinstyle": "round",
        "zorder": 2,
    }
    if edge.linestyle != "solid":
        line_kwargs["linestyle"] = edge.linestyle

    if len(points) > 2:
        for p1, p2 in zip(points[:-2], points[1:-1]):
            ax.plot([p1[0], p2[0]], [p1[1], p2[1]], **line_kwargs)

    tail = points[-2]
    head = points[-1]
    arrow = FancyArrowPatch(
        tail,
        head,
        arrowstyle="-|>",
        mutation_scale=11.5,
        lw=edge.lw,
        color=edge.color,
        linestyle=edge.linestyle,
        alpha=edge.alpha,
        connectionstyle="arc3,rad=0.0",
        zorder=2,
    )
    ax.add_patch(arrow)

    if edge.label:
        if edge.label_xy is not None:
            lx, ly = edge.label_xy
        else:
            lx = (tail[0] + head[0]) / 2.0
            ly = (tail[1] + head[1]) / 2.0
        ax.text(
            lx,
            ly,
            edge.label,
            ha="center",
            va="center",
            fontsize=8.1,
            color=MUTED,
            zorder=7,
            bbox=dict(facecolor="#FFFFFF", edgecolor="none", boxstyle="round,pad=0.22", alpha=0.97),
        )


def render_diagram(
    filename: str,
    title: str,
    subtitle: str,
    nodes: Iterable[Node],
    edges: Iterable[Edge],
    panels: Iterable[Panel],
    size: Tuple[float, float],
    xlim: Tuple[float, float],
    ylim: Tuple[float, float],
) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    nodes = list(nodes)
    node_map = {node.key: node for node in nodes}
    image_cache = {name: mpimg.imread(path) for name, path in base.ICON_MAP.items()}

    fig, ax = plt.subplots(figsize=size, dpi=320)
    fig.patch.set_facecolor(BACKGROUND)
    ax.set_facecolor(BACKGROUND)
    ax.set_xlim(*xlim)
    ax.set_ylim(*ylim)
    ax.axis("off")

    for panel in panels:
        _draw_panel(ax, panel)
    for edge in edges:
        _draw_edge(ax, node_map, edge)
    for node in nodes:
        _draw_node(ax, node, image_cache)

    title_x = xlim[0] + 1.5
    ax.text(
        title_x,
        ylim[1] - 1.8,
        title,
        ha="left",
        va="top",
        fontsize=21,
        color=TEXT,
        fontweight="bold",
        zorder=10,
    )
    ax.text(
        title_x,
        ylim[1] - 6.6,
        subtitle,
        ha="left",
        va="top",
        fontsize=11.0,
        color=MUTED,
        zorder=10,
    )
    ax.text(
        xlim[1] - 1.5,
        ylim[0] + 0.8,
        "Official Firebase and AWS service icons",
        ha="right",
        va="bottom",
        fontsize=7.8,
        color="#64748B",
        zorder=10,
    )

    png_path = OUT_DIR / filename
    pdf_path = png_path.with_suffix(".pdf")
    fig.savefig(png_path, bbox_inches="tight", pad_inches=0.18, facecolor=fig.get_facecolor())
    fig.savefig(pdf_path, bbox_inches="tight", pad_inches=0.18, facecolor=fig.get_facecolor())
    plt.close(fig)


def high_level_architecture() -> None:
    nodes = [
        N("users", "Judges / Operator", "users", 22, 82, w=24, group="client"),
        N("web", "Web App\n(Firebase Hosting)", "firebase_hosting", 18, 60, w=24, h=15, group="firebase"),
        N("mobile", "Mobile Judge App", "mobile", 44, 60, w=24, h=15, group="client"),
        N("rtdb", "Firebase Realtime DB\nsignals, events, scores", "firebase_rtdb", 82, 58, w=26, h=22, group="firebase"),
        N("judge05", "Judge05 / final AI score", "firebase_rtdb", 82, 28, w=26, h=15, group="firebase"),
        N("front", "Front Capture Node\n(Jetson)", "camera", 125, 63, w=25, group="edge"),
        N("left", "Left Capture Node\n(Jetson)", "camera", 125, 46, w=25, group="edge"),
        N("alb", "ALB", "alb", 161, 66, w=16, group="aws"),
        N("realtime", "Realtime API\n(ECS Fargate)", "ecs", 182, 66, w=24, group="aws"),
        N("s3", "S3 step\nimages", "s3", 161, 47, w=16, group="storage"),
        N("minor", "Minor async\npipeline", "lambda", 182, 47, w=24, group="aws"),
        N("agg", "AI Aggregator\n(ECS Fargate)", "fargate", 182, 28, w=24, group="aws"),
    ]

    panels = [
        P("Users + Apps", 6, 14, 52, 70, "client"),
        P("Firebase Control Plane", 68, 16, 28, 62, "firebase"),
        P("Jetson Edge", 108, 34, 34, 40, "edge"),
        P("AWS Cloud", 150, 14, 40, 70, "aws"),
    ]

    edges = [
        E("users", "web", src_side="bottom", dst_side="top", label="manage room", label_xy=(20, 72)),
        E("users", "mobile", src_side="bottom", dst_side="top"),
        E("web", "rtdb", src_side="right", dst_side="left", label="start / timer", label_xy=(48, 62)),
        E("mobile", "rtdb", src_side="right", dst_side="left", label="judge scores", label_xy=(56, 54)),
        E("rtdb", "front", src_side="right", dst_side="left", label="room binding", label_xy=(104, 62)),
        E("rtdb", "left", src_side="right", dst_side="left"),
        E("front", "alb", src_side="right", dst_side="left", label="frames", label_xy=(145, 66)),
        E("left", "alb", src_side="right", dst_side="left"),
        E("alb", "realtime", src_side="right", dst_side="left", label="/v1/frame", label_xy=(171, 70)),
        E("realtime", "s3", src_side="bottom", dst_side="top", label="step images", label_xy=(171, 57)),
        E("s3", "minor", src_side="right", dst_side="left"),
        E(
            "minor",
            "rtdb",
            src_side="left",
            dst_side="right",
            waypoints=((142, 38), (108, 38)),
            label="cloudStepResults",
            label_xy=(124, 40),
        ),
        E(
            "rtdb",
            "agg",
            src_side="right",
            dst_side="top",
            waypoints=((102, 58), (102, 40), (182, 40)),
            label="AI events",
            label_xy=(142, 42),
        ),
        E("agg", "judge05", src_side="left", dst_side="right", label="final score", label_xy=(132, 31)),
    ]

    render_diagram(
        "01_high_level_architecture.png",
        "High-Level Architecture",
        "Calm end-to-end view of Firebase control, Jetson capture, and AWS scoring services",
        nodes,
        edges,
        panels,
        size=(16.8, 9.4),
        xlim=(0, 196),
        ylim=(12, 96),
    )


def low_level_architecture() -> None:
    nodes = [
        N("web", "Web App\n(Firebase Hosting)", "firebase_hosting", 20, 94, w=24, h=15, group="firebase"),
        N("mobile", "Mobile App", "mobile", 46, 94, w=22, h=15, group="client"),
        N("auth", "Firebase Auth", "firebase_auth", 20, 77, w=22, group="firebase"),
        N("rtdb", "Firebase Realtime DB", "firebase_rtdb", 46, 77, w=26, group="firebase"),
        N("binding", "Deployment binding\nsystem/aiDeployments", "firebase_base", 33, 57, w=30, h=16, group="firebase"),
        N("judge05", "Judge05 + final scores", "firebase_rtdb", 33, 28, w=31, h=15, group="firebase"),
        N("front", "Front Capture Node", "camera", 82, 91, w=26, group="edge"),
        N("left", "Left Capture Node", "camera", 82, 76, w=26, group="edge"),
        N("alb", "Application Load Balancer", "alb", 122, 91, w=30, group="aws"),
        N("realtime", "Realtime API\n(ECS service)", "ecs", 154, 91, w=32, h=16, group="aws"),
        N("ecr", "Amazon ECR", "ecr", 199, 95, w=20, group="aws"),
        N("secrets", "Secrets Manager\nFirebase Admin JSON", "secrets_manager", 199, 78, w=24, h=15, group="aws"),
        N("s3", "S3 bucket\npoomsae-realtime-images", "s3", 120, 68, w=28, h=16, group="storage"),
        N("collector", "Lambda Collector", "lambda", 154, 68, w=24, group="aws"),
        N("ddb", "DynamoDB\nstep manifest", "dynamodb", 186, 68, w=26, h=16, group="storage"),
        N("sqs", "SQS minor jobs", "sqs", 154, 49, w=26, h=16, group="aws"),
        N("worker", "Lambda Worker\n(minor rules)", "lambda", 186, 49, w=26, h=16, group="aws"),
        N("agg", "AI Aggregator\n(ECS service)", "fargate", 154, 28, w=28, h=16, group="aws"),
        N("cw", "CloudWatch Logs", "cloudwatch", 199, 28, w=24, group="aws"),
    ]

    panels = [
        P("Firebase Platform", 6, 12, 52, 86, "firebase"),
        P("Jetson Capture Layer", 64, 68, 36, 32, "edge"),
        P("AWS Realtime + Minor Scoring", 106, 12, 100, 86, "aws"),
    ]

    edges = [
        E("web", "rtdb", src_side="bottom", dst_side="top", label="room / start", label_xy=(36, 86)),
        E("mobile", "rtdb", src_side="bottom", dst_side="top", label="judge inputs", label_xy=(53, 86)),
        E("auth", "web", src_side="top", dst_side="bottom", label="identity", label_xy=(20, 86)),
        E("rtdb", "binding", src_side="bottom", dst_side="top", label="deployment path", label_xy=(46, 67)),
        E("binding", "front", src_side="right", dst_side="left", label="currentRoomId", label_xy=(60, 65)),
        E("binding", "left", src_side="right", dst_side="left"),
        E("front", "alb", src_side="right", dst_side="left", label="JPEG frames", label_xy=(105, 92)),
        E("left", "alb", src_side="right", dst_side="left", waypoints=((104, 76),), label_xy=None),
        E("alb", "realtime", src_side="right", dst_side="left", label="/v1/frame", label_xy=(138, 96)),
        E(
            "realtime",
            "rtdb",
            src_side="left",
            dst_side="right",
            waypoints=((106, 84),),
            label="events + deviceScores",
            label_xy=(98, 86),
        ),
        E("realtime", "s3", src_side="bottom", dst_side="top", label="step images", label_xy=(137, 79)),
        E("s3", "collector", src_side="right", dst_side="left"),
        E("collector", "ddb", src_side="right", dst_side="left", label="manifest update", label_xy=(170, 73)),
        E("collector", "sqs", src_side="bottom", dst_side="top", label="queue when ready", label_xy=(149, 58)),
        E("sqs", "worker", src_side="right", dst_side="left"),
        E(
            "worker",
            "rtdb",
            src_side="left",
            dst_side="bottom",
            waypoints=((114, 40), (46, 40)),
            label="cloudStepResults",
            label_xy=(96, 42),
        ),
        E(
            "rtdb",
            "agg",
            src_side="bottom",
            dst_side="left",
            waypoints=((46, 28), (114, 28)),
            label="events + cloud results",
            label_xy=(100, 31),
        ),
        E("agg", "judge05", src_side="left", dst_side="right", label="final score", label_xy=(95, 31)),
        E("ecr", "realtime", src_side="left", dst_side="top", color=SOFT_LINE, lw=1.6, linestyle="--", alpha=0.85, label="container image", label_xy=(178, 101)),
        E("secrets", "realtime", src_side="left", dst_side="right", color=SOFT_LINE, lw=1.6, linestyle="--", alpha=0.85, label="service account", label_xy=(178, 84)),
        E("agg", "cw", src_side="right", dst_side="left", color=SOFT_LINE, lw=1.6, linestyle="--", alpha=0.9, label="logs", label_xy=(176, 33)),
    ]

    render_diagram(
        "02_low_level_architecture.png",
        "Low-Level Architecture",
        "Detailed service map with clearer lanes for runtime flow, async minor scoring, and score publication",
        nodes,
        edges,
        panels,
        size=(18.5, 10.6),
        xlim=(0, 214),
        ylim=(12, 112),
    )


def high_level_process() -> None:
    nodes = [
        N("p1", "1. Room created\nand round starts", "firebase_hosting", 16, 30, w=22, h=16, group="firebase"),
        N("p2", "2. Firebase signals\nstart / timer", "firebase_rtdb", 42, 30, w=22, h=16, group="firebase"),
        N("p3", "3. Front / left capture\nnodes stream frames", "camera", 68, 30, w=24, h=16, group="edge"),
        N("p4", "4. Realtime API detects\nsteps and major errors", "ecs", 96, 30, w=24, h=16, group="aws"),
        N("p5", "5. Step images land in S3\nfor async minor checks", "s3", 124, 30, w=24, h=16, group="storage"),
        N("p6", "6. Aggregator combines\nmajor + minor deductions", "fargate", 152, 30, w=26, h=16, group="aws"),
        N("p7", "7. Judge05 and final score\nwritten to Firebase", "firebase_rtdb", 180, 30, w=26, h=16, group="firebase"),
    ]

    edges = [
        E("p1", "p2"),
        E("p2", "p3"),
        E("p3", "p4"),
        E("p4", "p5"),
        E("p5", "p6"),
        E("p6", "p7"),
    ]

    render_diagram(
        "03_high_level_process.png",
        "High-Level Process Diagram",
        "Straight-through scoring lifecycle with a single calm left-to-right flow",
        nodes,
        edges,
        [],
        size=(17.2, 4.9),
        xlim=(4, 194),
        ylim=(12, 44),
    )


def low_level_process() -> None:
    nodes = [
        N("n1", "1. Web app creates room\n+ writes startSignal", "firebase_hosting", 20, 100, w=24, h=16, group="firebase"),
        N("n2", "2. Firebase binding resolves\ncurrentRoomId", "firebase_rtdb", 56, 100, w=24, h=16, group="firebase"),
        N("n3", "3. Front / left capture nodes\nstart frame streaming", "camera", 92, 100, w=26, h=16, group="edge"),
        N("n4", "4. ALB routes /v1/frame\ninto realtime API tasks", "alb", 128, 100, w=26, h=16, group="aws"),
        N("n5", "5. Realtime API runs sequence\nmodel in memory", "ecs", 164, 100, w=26, h=16, group="aws"),
        N("n6", "6. Step capture image\nuploaded to S3", "s3", 198, 100, w=24, h=16, group="storage"),
        N("n7", "7. Major event written to\nFirebase step_capture / major_error", "firebase_rtdb", 164, 58, w=28, h=17, group="firebase"),
        N("n8", "8. S3 ObjectCreated invokes\ncollector Lambda", "lambda", 198, 78, w=24, h=16, group="aws"),
        N("n9", "9. Collector updates\nDynamoDB manifest", "dynamodb", 198, 56, w=24, h=16, group="storage"),
        N("n10", "10. Collector sends SQS job\nwhen all views arrive", "sqs", 198, 34, w=24, h=16, group="aws"),
        N("n11", "11. Worker Lambda loads images\nand runs minor rules", "lambda", 164, 34, w=26, h=16, group="aws"),
        N("n12", "12. Worker writes\ncloudStepResults", "firebase_rtdb", 128, 34, w=24, h=16, group="firebase"),
        N("n13", "13. Aggregator waits for\nmajor + minor results", "fargate", 92, 34, w=26, h=16, group="aws"),
        N("n14", "14. Aggregator writes\nfinalJudgeScores / Judge05", "firebase_rtdb", 56, 34, w=26, h=16, group="firebase"),
        N("n15", "15. Mobile / web displays\nfinal AI score", "mobile", 20, 34, w=24, h=16, group="client"),
    ]

    panels = [
        P("Realtime path", 8, 88, 202, 22, "process"),
        P("Async minor branch", 184, 24, 28, 62, "process"),
        P("Final scoring", 8, 22, 172, 22, "process"),
    ]

    edges = [
        E("n1", "n2"),
        E("n2", "n3"),
        E("n3", "n4"),
        E("n4", "n5"),
        E("n5", "n6", label="step image", label_xy=(182, 106)),
        E("n6", "n8", src_side="bottom", dst_side="top"),
        E("n8", "n9", src_side="bottom", dst_side="top"),
        E("n9", "n10", src_side="bottom", dst_side="top"),
        E("n10", "n11", src_side="left", dst_side="right"),
        E("n11", "n12", src_side="left", dst_side="right", label="minor result", label_xy=(118, 41)),
        E(
            "n5",
            "n7",
            src_side="bottom",
            dst_side="top",
            label="major event",
            label_xy=(164, 78),
        ),
        E("n12", "n13", src_side="left", dst_side="right"),
        E(
            "n7",
            "n13",
            src_side="left",
            dst_side="top",
            waypoints=((118, 58), (92, 58)),
            label="major events",
            label_xy=(110, 62),
        ),
        E("n13", "n14", src_side="left", dst_side="right"),
        E("n14", "n15", src_side="left", dst_side="right"),
    ]

    render_diagram(
        "04_low_level_process.png",
        "Low-Level Process Diagram",
        "Detailed event flow with a clean branch for async minor scoring and a separate merge stage for final scoring",
        nodes,
        edges,
        panels,
        size=(18.2, 10.2),
        xlim=(0, 222),
        ylim=(18, 116),
    )


def aws_services_only() -> None:
    nodes = [
        N("alb", "Application Load Balancer", "alb", 28, 88, w=28, group="aws"),
        N("realtime", "ECS Realtime API Service", "ecs", 68, 88, w=28, group="aws"),
        N("s3", "S3 step image bucket", "s3", 108, 88, w=26, group="storage"),
        N("collector", "Lambda Collector", "lambda", 28, 60, w=24, group="aws"),
        N("ddb", "DynamoDB manifest", "dynamodb", 68, 60, w=24, group="storage"),
        N("sqs", "SQS minor jobs queue", "sqs", 108, 60, w=26, group="aws"),
        N("ecr", "Amazon ECR", "ecr", 28, 32, w=22, group="aws"),
        N("agg", "ECS Aggregator Service", "fargate", 68, 32, w=28, group="aws"),
        N("worker", "Lambda Minor Worker", "lambda", 108, 32, w=26, group="aws"),
        N("secrets", "Secrets Manager", "secrets_manager", 28, 10, w=22, group="aws"),
        N("cw", "CloudWatch Logs", "cloudwatch", 108, 10, w=24, group="aws"),
    ]

    panels = [
        P("AWS Cloud Services", 8, 2, 114, 92, "aws"),
    ]

    edges = [
        E("alb", "realtime", label="/v1/frame", label_xy=(48, 94)),
        E("realtime", "s3"),
        E("s3", "collector", src_side="bottom", dst_side="top", waypoints=((108, 74), (28, 74)), label="ObjectCreated", label_xy=(68, 76)),
        E("collector", "ddb"),
        E("ddb", "sqs"),
        E("sqs", "worker", src_side="bottom", dst_side="top"),
        E("worker", "agg", src_side="left", dst_side="right", label="cloudStepResults", label_xy=(88, 39)),
        E("realtime", "agg", src_side="bottom", dst_side="top", label="major results", label_xy=(68, 49)),
        E("ecr", "realtime", color=SOFT_LINE, lw=1.5, linestyle="--", alpha=0.85, label="images", label_xy=(48, 52)),
        E("secrets", "agg", color=SOFT_LINE, lw=1.5, linestyle="--", alpha=0.85, waypoints=((48, 10), (48, 22), (68, 22)), label="Firebase credentials", label_xy=(47, 20)),
        E("agg", "cw", color=SOFT_LINE, lw=1.5, linestyle="--", alpha=0.9, label="logs", label_xy=(88, 20)),
        E("worker", "cw", color=SOFT_LINE, lw=1.4, linestyle="--", alpha=0.8),
        E("collector", "cw", color=SOFT_LINE, lw=1.4, linestyle="--", alpha=0.8, waypoints=((122, 60), (122, 10))),
    ]

    render_diagram(
        "05_aws_services_only.png",
        "AWS Services Diagram",
        "Runtime view of the AWS services that power realtime inference, async minor checks, and final aggregation",
        nodes,
        edges,
        panels,
        size=(14.7, 9.1),
        xlim=(0, 128),
        ylim=(0, 104),
    )


def component_firebase_platform() -> None:
    nodes = [
        N("hosting", "Firebase Hosting\n(Web App)", "firebase_hosting", 32, 56, w=34, h=16, group="firebase"),
        N("mobile", "Mobile App", "mobile", 86, 56, w=28, h=16, group="client"),
        N("auth", "Firebase Auth", "firebase_auth", 32, 32, w=30, h=16, group="firebase"),
        N("rtdb", "Realtime Database\nsignals, events, scores", "firebase_rtdb", 86, 32, w=38, h=17, group="firebase"),
        N("judge", "Judge05 + finalJudgeScores", "firebase_rtdb", 59, 10, w=40, h=16, group="firebase"),
    ]

    panels = [P("Firebase Platform", 8, 2, 104, 66, "firebase")]

    edges = [
        E("auth", "hosting", src_side="top", dst_side="bottom", label="identity", label_xy=(32, 45)),
        E("hosting", "rtdb", src_side="bottom", dst_side="top", label="room controls", label_xy=(60, 46), waypoints=((59, 46),)),
        E("mobile", "rtdb", src_side="bottom", dst_side="top", label="judge inputs", label_xy=(86, 46)),
        E("rtdb", "judge", src_side="bottom", dst_side="top", label="score publication", label_xy=(86, 20)),
    ]

    render_diagram(
        "06_component_firebase_platform.png",
        "Component Diagram: Firebase Platform",
        "Control and score backbone for the web app, mobile judges, and final score publishing",
        nodes,
        edges,
        panels,
        size=(11.4, 7.2),
        xlim=(0, 118),
        ylim=(0, 74),
    )


def component_capture_nodes() -> None:
    nodes = [
        N("binding", "Firebase binding\ncurrentRoomId", "firebase_rtdb", 20, 54, w=28, h=16, group="firebase"),
        N("heartbeat", "Device heartbeat /\nstatus to Firebase", "firebase_rtdb", 20, 22, w=28, h=16, group="firebase"),
        N("front", "Front Capture Node\n(capture_node)", "camera", 64, 54, w=30, h=16, group="edge"),
        N("left", "Left Capture Node\n(capture_node)", "camera", 64, 22, w=30, h=16, group="edge"),
        N("alb", "AWS Realtime API Endpoint\n(ALB)", "alb", 108, 38, w=30, h=16, group="aws"),
    ]

    panels = [P("Jetson Capture Nodes", 8, 4, 112, 64, "edge")]

    edges = [
        E("binding", "front", label="room binding", label_xy=(42, 60)),
        E("binding", "left"),
        E("front", "alb", waypoints=((84, 54), (84, 46)), label="frames", label_xy=(90, 52)),
        E("left", "alb", waypoints=((84, 22), (84, 30))),
        E("front", "heartbeat", src_side="left", dst_side="top", waypoints=((40, 54), (32, 54), (32, 30)), label="heartbeat", label_xy=(34, 40)),
        E("left", "heartbeat", src_side="left", dst_side="right"),
    ]

    render_diagram(
        "07_component_capture_nodes.png",
        "Component Diagram: Jetson Capture Nodes",
        "Front and left Jetson services subscribe to room state, stream frames, and publish device heartbeat",
        nodes,
        edges,
        panels,
        size=(11.8, 7.0),
        xlim=(0, 126),
        ylim=(0, 72),
    )


def component_realtime_api() -> None:
    nodes = [
        N("alb", "ALB /v1/frame", "alb", 18, 54, w=24, h=15, group="aws"),
        N("realtime", "Realtime API Service\n(ECS Fargate)", "ecs", 56, 54, w=30, h=16, group="aws"),
        N("s3", "S3 step images", "s3", 104, 54, w=26, h=15, group="storage"),
        N("model", "Sequence model\n(front + left)", "fargate", 56, 28, w=30, h=16, group="aws"),
        N("events", "Firebase events\nstep_capture / major_error", "firebase_rtdb", 104, 28, w=34, h=16, group="firebase"),
        N("secrets", "Secrets Manager\nFirebase JSON", "secrets_manager", 18, 10, w=26, h=15, group="aws"),
        N("cw", "CloudWatch Logs", "cloudwatch", 56, 10, w=26, h=15, group="aws"),
    ]

    panels = [P("AWS Realtime API", 6, 2, 118, 62, "aws")]

    edges = [
        E("alb", "realtime", label="frames", label_xy=(37, 60)),
        E("realtime", "model", src_side="bottom", dst_side="top", label="in-memory inference", label_xy=(56, 41)),
        E("model", "s3", label="step JPG", label_xy=(82, 38), waypoints=((80, 28),)),
        E("model", "events", label="major / step events", label_xy=(86, 22)),
        E("secrets", "realtime", color=SOFT_LINE, lw=1.5, linestyle="--", alpha=0.85, label="credentials", label_xy=(30, 30)),
        E("realtime", "cw", color=SOFT_LINE, lw=1.5, linestyle="--", alpha=0.9, label="logs", label_xy=(63, 18)),
    ]

    render_diagram(
        "08_component_realtime_api.png",
        "Component Diagram: AWS Realtime API",
        "Realtime inference path from ALB ingress through sequence detection, step image capture, and event publication",
        nodes,
        edges,
        panels,
        size=(11.9, 7.1),
        xlim=(0, 130),
        ylim=(0, 68),
    )


def component_minor_async() -> None:
    nodes = [
        N("s3", "S3 step images", "s3", 20, 56, w=28, h=16, group="storage"),
        N("collector", "Collector Lambda", "lambda", 56, 56, w=28, h=16, group="aws"),
        N("ddb", "DynamoDB manifest", "dynamodb", 96, 56, w=30, h=16, group="storage"),
        N("sqs", "SQS queue", "sqs", 56, 28, w=26, h=16, group="aws"),
        N("worker", "Minor Worker Lambda\n(loads images + rules)", "lambda", 96, 28, w=32, h=16, group="aws"),
        N("rules", "Handwritten rules\n(front thresholds)", "fargate", 96, 8, w=32, h=16, group="aws"),
        N("firebase", "cloudStepResults\n(minorErrorDetected)", "firebase_rtdb", 20, 8, w=30, h=16, group="firebase"),
    ]

    panels = [P("Async Minor Pipeline", 6, 0, 124, 64, "aws")]

    edges = [
        E("s3", "collector", label="ObjectCreated", label_xy=(38, 62)),
        E("collector", "ddb", label="upsert stepKey", label_xy=(76, 62)),
        E("collector", "sqs", src_side="bottom", dst_side="top", label="queue when ready", label_xy=(56, 42)),
        E("sqs", "worker", label="event", label_xy=(76, 34)),
        E("worker", "rules", src_side="bottom", dst_side="top", label="evaluate step", label_xy=(96, 17)),
        E("rules", "firebase", src_side="left", dst_side="right", label="write deductions", label_xy=(58, 9)),
    ]

    render_diagram(
        "09_component_minor_async_pipeline.png",
        "Component Diagram: Async Minor Pipeline",
        "Simple storage-to-queue-to-worker view of the minor scoring pipeline with clean output back to Firebase",
        nodes,
        edges,
        panels,
        size=(12.0, 6.8),
        xlim=(0, 134),
        ylim=(-2, 70),
    )


def component_aggregator() -> None:
    nodes = [
        N("events", "Firebase events +\ndeviceScores", "firebase_rtdb", 20, 62, w=30, h=16, group="firebase"),
        N("cloud", "Firebase\ncloudStepResults", "firebase_rtdb", 20, 36, w=30, h=16, group="firebase"),
        N("agg", "Poomsae AI Aggregator\n(ECS Fargate)", "fargate", 64, 49, w=32, h=17, group="aws"),
        N("formula", "Score formula\nbase - major - minor", "aws_general", 64, 16, w=32, h=16, group="process"),
        N("final", "finalJudgeScores", "firebase_rtdb", 114, 62, w=30, h=16, group="firebase"),
        N("judge", "Judge05 path\npoomsae1_left / poomsae2_right", "firebase_rtdb", 114, 36, w=36, h=16, group="firebase"),
        N("cw", "CloudWatch Logs", "cloudwatch", 64, 82, w=26, h=15, group="aws"),
    ]

    panels = [P("Final Aggregation", 6, 4, 124, 86, "aws")]

    edges = [
        E("events", "agg", label="major inputs", label_xy=(42, 58)),
        E("cloud", "agg", label="minor deductions", label_xy=(42, 41)),
        E("agg", "formula", src_side="bottom", dst_side="top", label="compute", label_xy=(64, 31)),
        E("formula", "final", label="write summary", label_xy=(90, 24), waypoints=((92, 16), (92, 62))),
        E("formula", "judge", label="write official score", label_xy=(93, 16), waypoints=((100, 16), (100, 36))),
        E("agg", "cw", src_side="top", dst_side="bottom", color=SOFT_LINE, lw=1.5, linestyle="--", alpha=0.9, label="logs", label_xy=(64, 69)),
    ]

    render_diagram(
        "10_component_final_aggregator.png",
        "Component Diagram: Final Aggregator",
        "Focused merge of major and minor deductions into the final Firebase score outputs",
        nodes,
        edges,
        panels,
        size=(12.0, 7.2),
        xlim=(0, 136),
        ylim=(0, 92),
    )


def write_index() -> None:
    content = """# Professional Architecture Diagram Pack

Refined architecture and process diagrams with calmer spacing, simpler lanes, and original Firebase/AWS service icons.

## Diagrams

1. `01_high_level_architecture.png`
2. `02_low_level_architecture.png`
3. `03_high_level_process.png`
4. `04_low_level_process.png`
5. `05_aws_services_only.png`
6. `06_component_firebase_platform.png`
7. `07_component_capture_nodes.png`
8. `08_component_realtime_api.png`
9. `09_component_minor_async_pipeline.png`
10. `10_component_final_aggregator.png`
"""
    (OUT_DIR / "README.md").write_text(content, encoding="utf-8")


def main() -> None:
    base._ensure_assets()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    high_level_architecture()
    low_level_architecture()
    high_level_process()
    low_level_process()
    aws_services_only()
    component_firebase_platform()
    component_capture_nodes()
    component_realtime_api()
    component_minor_async()
    component_aggregator()
    write_index()
    print(f"Generated diagrams in: {OUT_DIR}")


if __name__ == "__main__":
    main()
