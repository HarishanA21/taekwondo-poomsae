#!/usr/bin/env python3
from __future__ import annotations

import os
import textwrap
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, Iterable, List, Tuple

os.environ.setdefault("MPLCONFIGDIR", "/tmp/mplconfig")
os.environ.setdefault("XDG_CACHE_HOME", "/tmp")

import matplotlib

matplotlib.use("Agg")

import matplotlib.image as mpimg
import matplotlib.pyplot as plt
from matplotlib.offsetbox import AnnotationBbox, OffsetImage
from matplotlib.patches import FancyArrowPatch, FancyBboxPatch, Rectangle


ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "docs" / "architecture" / "diagrams"

SITE_PACKAGES_RES = Path(
    "/Library/Frameworks/Python.framework/Versions/3.11/lib/python3.11/site-packages/resources"
)


ICON_MAP = {
    "firebase_hosting": SITE_PACKAGES_RES / "firebase/develop/hosting.png",
    "firebase_rtdb": SITE_PACKAGES_RES / "firebase/develop/realtime-database.png",
    "firebase_auth": SITE_PACKAGES_RES / "firebase/develop/authentication.png",
    "firebase_base": SITE_PACKAGES_RES / "firebase/base/firebase.png",
    "mobile": SITE_PACKAGES_RES / "generic/device/mobile.png",
    "users": SITE_PACKAGES_RES / "aws/general/users.png",
    "client": SITE_PACKAGES_RES / "aws/general/client.png",
    "camera": SITE_PACKAGES_RES / "aws/iot/iot-camera.png",
    "alb": SITE_PACKAGES_RES / "aws/network/elb-application-load-balancer.png",
    "ecs": SITE_PACKAGES_RES / "aws/compute/elastic-container-service.png",
    "fargate": SITE_PACKAGES_RES / "aws/compute/fargate.png",
    "s3": SITE_PACKAGES_RES / "aws/storage/simple-storage-service-s3.png",
    "dynamodb": SITE_PACKAGES_RES / "aws/database/dynamodb.png",
    "sqs": SITE_PACKAGES_RES / "aws/integration/simple-queue-service-sqs.png",
    "lambda": SITE_PACKAGES_RES / "aws/compute/lambda.png",
    "cloudwatch": SITE_PACKAGES_RES / "aws/management/cloudwatch.png",
    "secrets_manager": SITE_PACKAGES_RES / "aws/security/secrets-manager.png",
    "ecr": SITE_PACKAGES_RES / "aws/compute/ec2-container-registry.png",
    "api_gateway": SITE_PACKAGES_RES / "aws/network/api-gateway.png",
    "aws_general": SITE_PACKAGES_RES / "aws/general/general.png",
}


GROUP_STYLE = {
    "client": {"face": "#FEF3C7", "edge": "#B45309"},
    "firebase": {"face": "#FFF7ED", "edge": "#C2410C"},
    "edge": {"face": "#ECFDF5", "edge": "#047857"},
    "aws": {"face": "#EFF6FF", "edge": "#1D4ED8"},
    "storage": {"face": "#EEF2FF", "edge": "#4338CA"},
    "process": {"face": "#F8FAFC", "edge": "#334155"},
}


@dataclass
class Node:
    key: str
    label: str
    icon: str
    x: float
    y: float
    w: float = 18.0
    h: float = 10.0
    group: str = "process"


@dataclass
class Boundary:
    label: str
    x: float
    y: float
    w: float
    h: float
    edge_color: str
    fill_color: str = "#FFFFFF"
    alpha: float = 0.06
    linestyle: str = "--"


@dataclass
class Edge:
    src: str
    src_side: str
    dst: str
    dst_side: str
    label: str = ""
    rad: float = 0.0
    color: str = "#334155"
    lw: float = 1.8


def _ensure_assets() -> None:
    missing = [k for k, p in ICON_MAP.items() if not p.exists()]
    if missing:
        raise RuntimeError(f"Missing icon files: {missing}")


def _anchor(node: Node, side: str) -> Tuple[float, float]:
    if side == "left":
        return node.x - node.w / 2.0, node.y
    if side == "right":
        return node.x + node.w / 2.0, node.y
    if side == "top":
        return node.x, node.y + node.h / 2.0
    if side == "bottom":
        return node.x, node.y - node.h / 2.0
    raise ValueError(f"Unknown side: {side}")


def _draw_node(ax, node: Node, image_cache: Dict[str, object]) -> None:
    style = GROUP_STYLE.get(node.group, GROUP_STYLE["process"])
    box = FancyBboxPatch(
        (node.x - node.w / 2.0, node.y - node.h / 2.0),
        node.w,
        node.h,
        boxstyle="round,pad=0.02,rounding_size=1.8",
        linewidth=1.6,
        edgecolor=style["edge"],
        facecolor=style["face"],
    )
    ax.add_patch(box)

    icon_img = image_cache[node.icon]
    icon = OffsetImage(icon_img, zoom=0.10)
    icon_box = AnnotationBbox(
        icon,
        (node.x - node.w * 0.32, node.y + node.h * 0.13),
        frameon=False,
        box_alignment=(0.5, 0.5),
    )
    ax.add_artist(icon_box)

    wrapped = "\n".join(textwrap.wrap(node.label, width=24))
    ax.text(
        node.x + node.w * 0.06,
        node.y,
        wrapped,
        ha="center",
        va="center",
        fontsize=9.2,
        color="#0F172A",
        fontweight="semibold",
    )


def _draw_edge(ax, nodes: Dict[str, Node], edge: Edge) -> None:
    src = nodes[edge.src]
    dst = nodes[edge.dst]
    p1 = _anchor(src, edge.src_side)
    p2 = _anchor(dst, edge.dst_side)
    arrow = FancyArrowPatch(
        p1,
        p2,
        arrowstyle="-|>",
        mutation_scale=10,
        lw=edge.lw,
        color=edge.color,
        connectionstyle=f"arc3,rad={edge.rad}",
    )
    ax.add_patch(arrow)
    if edge.label:
        mx = (p1[0] + p2[0]) / 2.0
        my = (p1[1] + p2[1]) / 2.0 + (2.4 if edge.rad == 0 else edge.rad * 18)
        ax.text(
            mx,
            my,
            edge.label,
            ha="center",
            va="center",
            fontsize=8.1,
            color="#1E293B",
            bbox=dict(
                facecolor="white",
                edgecolor="none",
                alpha=0.86,
                boxstyle="round,pad=0.18",
            ),
        )


def _draw_boundary(ax, b: Boundary) -> None:
    rect = Rectangle(
        (b.x, b.y),
        b.w,
        b.h,
        linewidth=1.4,
        edgecolor=b.edge_color,
        facecolor=b.fill_color,
        alpha=b.alpha,
        linestyle=b.linestyle,
    )
    ax.add_patch(rect)
    if b.label:
        ax.text(
            b.x + 1.2,
            b.y + b.h - 5.0,
            b.label,
            fontsize=10.2,
            color=b.edge_color,
            fontweight="bold",
            ha="left",
            va="top",
        )


def render_diagram(
    filename: str,
    title: str,
    subtitle: str,
    nodes: Iterable[Node],
    edges: Iterable[Edge],
    boundaries: Iterable[Boundary],
    size: Tuple[float, float],
    xlim: Tuple[float, float],
    ylim: Tuple[float, float],
) -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    nodes = list(nodes)
    node_map = {n.key: n for n in nodes}
    image_cache = {name: mpimg.imread(path) for name, path in ICON_MAP.items()}

    fig, ax = plt.subplots(figsize=size, dpi=220)
    ax.set_xlim(*xlim)
    ax.set_ylim(*ylim)
    ax.axis("off")
    ax.set_facecolor("#F8FAFC")

    for b in boundaries:
        _draw_boundary(ax, b)

    for e in edges:
        _draw_edge(ax, node_map, e)

    for n in nodes:
        _draw_node(ax, n, image_cache)

    ax.text(
        xlim[0] + 1.0,
        ylim[1] - 1.2,
        title,
        ha="left",
        va="top",
        fontsize=16,
        fontweight="bold",
        color="#0F172A",
    )
    ax.text(
        xlim[0] + 1.0,
        ylim[1] - 4.6,
        subtitle,
        ha="left",
        va="top",
        fontsize=10.3,
        color="#334155",
    )
    fig.savefig(OUT_DIR / filename, bbox_inches="tight")
    plt.close(fig)


def high_level_architecture() -> None:
    nodes = [
        Node("users", "Judges / Operator", "users", 8, 89, group="client"),
        Node("web", "Web App\n(Firebase Hosting)", "firebase_hosting", 22, 82, group="firebase"),
        Node("mobile", "Mobile App", "mobile", 40, 82, group="client"),
        Node("rtdb", "Firebase Realtime DB\n(Control + Scores)", "firebase_rtdb", 30, 66, group="firebase", w=23),
        Node("front", "Front Capture Node\n(Jetson)", "camera", 69, 68, group="edge"),
        Node("left", "Left Capture Node\n(Jetson)", "camera", 88, 68, group="edge"),
        Node("alb", "ALB", "alb", 108, 68, group="aws", w=14),
        Node("realtime", "Realtime API\n(ECS Fargate)", "ecs", 126, 68, group="aws", w=22),
        Node("s3", "S3 Step Images", "s3", 108, 50, group="storage", w=18),
        Node("minor", "Minor Async Pipeline\n(DynamoDB + SQS + Lambda)", "lambda", 126, 45, group="aws", w=30),
        Node("agg", "Poomsae AI Aggregator\n(ECS Fargate)", "fargate", 126, 27, group="aws", w=24),
        Node("judge05", "Judge05 + Final AI Score\n(Firebase)", "firebase_rtdb", 30, 27, group="firebase", w=23),
    ]

    edges = [
        Edge("users", "right", "web", "left", "manage room"),
        Edge("users", "right", "mobile", "left", "judge scoring"),
        Edge("web", "bottom", "rtdb", "top", "startSignal / timerSignal"),
        Edge("mobile", "bottom", "rtdb", "top", "judge inputs", rad=0.1),
        Edge("rtdb", "right", "front", "left", "room binding"),
        Edge("rtdb", "right", "left", "left", "room binding", rad=-0.12),
        Edge("front", "right", "alb", "left", "frames"),
        Edge("left", "right", "alb", "left", "frames", rad=-0.12),
        Edge("alb", "right", "realtime", "left", "/v1/frame"),
        Edge("realtime", "left", "rtdb", "right", "major_error + step_capture", rad=0.23),
        Edge("realtime", "left", "s3", "right", "key-step JPGs", rad=0.10),
        Edge("s3", "right", "minor", "left", "ObjectCreated"),
        Edge("minor", "left", "rtdb", "right", "cloudStepResults", rad=-0.18),
        Edge("rtdb", "right", "agg", "left", "events + cloudStepResults", rad=-0.05),
        Edge("agg", "left", "judge05", "right", "finalJudgeScores / Judge05"),
        Edge("judge05", "top", "mobile", "bottom", "display score", rad=0.12),
    ]

    boundaries = [
        Boundary("", 5, 20, 46, 72, "#C2410C"),
        Boundary("Jetson Edge", 58, 54, 36, 24, "#047857"),
        Boundary("AWS Cloud", 98, 18, 57, 72, "#1D4ED8"),
    ]

    render_diagram(
        "01_high_level_architecture.png",
        "High-Level Architecture",
        "Firebase control plane + AWS inference/minor scoring pipeline",
        nodes,
        edges,
        boundaries,
        size=(18, 10),
        xlim=(0, 160),
        ylim=(10, 98),
    )


def low_level_architecture() -> None:
    nodes = [
        Node("web", "Web App\n(Firebase Hosting)", "firebase_hosting", 14, 104, group="firebase"),
        Node("mobile", "Mobile App", "mobile", 34, 104, group="client"),
        Node("auth", "Firebase Auth", "firebase_auth", 14, 88, group="firebase"),
        Node("rtdb", "Firebase Realtime DB", "firebase_rtdb", 34, 88, group="firebase", w=24),
        Node("binding", "Deployment Binding\nsystem/aiDeployments/... ", "firebase_base", 34, 73, group="firebase", w=24),
        Node("front", "Front Capture Node", "camera", 66, 101, group="edge"),
        Node("left", "Left Capture Node", "camera", 86, 101, group="edge"),
        Node("alb", "Application\nLoad Balancer", "alb", 110, 101, group="aws", w=20),
        Node("realtime", "ECS Service\npoomsae-realtime-api", "ecs", 132, 101, group="aws", w=27),
        Node("s3", "S3 Bucket\npoomsae-realtime-images", "s3", 110, 80, group="storage", w=24),
        Node("ddb", "DynamoDB\npoomsae-step-manifest", "dynamodb", 132, 80, group="storage", w=24),
        Node("collector", "Lambda Collector\n(ObjectCreated)", "lambda", 110, 61, group="aws", w=22),
        Node("sqs", "SQS Queue\npoomsae-minor-step-jobs", "sqs", 132, 61, group="aws", w=24),
        Node("worker", "Lambda Worker\n(handwritten rules)", "lambda", 132, 43, group="aws", w=24),
        Node("agg", "ECS Service\npoomsae-ai-aggregator", "fargate", 132, 25, group="aws", w=27),
        Node("ecr", "Amazon ECR", "ecr", 153, 101, group="aws", w=16),
        Node("secrets", "Secrets Manager\nFirebase Admin JSON", "secrets_manager", 153, 80, group="aws", w=20),
        Node("cw", "CloudWatch Logs", "cloudwatch", 153, 52, group="aws", w=20),
        Node("judge05", "Judge05 + finalJudgeScores", "firebase_rtdb", 34, 25, group="firebase", w=24),
    ]

    edges = [
        Edge("web", "right", "rtdb", "left", "room/start"),
        Edge("mobile", "bottom", "rtdb", "top", "judge inputs"),
        Edge("auth", "right", "web", "left", "auth"),
        Edge("rtdb", "bottom", "binding", "top", "sync deployment path"),
        Edge("binding", "right", "front", "left", "currentRoomId"),
        Edge("binding", "right", "left", "left", "currentRoomId", rad=-0.10),
        Edge("front", "right", "alb", "left", "JPEG stream"),
        Edge("left", "right", "alb", "left", "JPEG stream", rad=-0.12),
        Edge("alb", "right", "realtime", "left", "/v1/frame"),
        Edge("realtime", "left", "rtdb", "right", "events + deviceScores", rad=0.22),
        Edge("realtime", "left", "s3", "top", "step images", rad=0.06),
        Edge("s3", "bottom", "collector", "top", "ObjectCreated trigger"),
        Edge("collector", "right", "ddb", "left", "Update step manifest"),
        Edge("collector", "right", "sqs", "left", "enqueue when views ready", rad=-0.12),
        Edge("sqs", "bottom", "worker", "top", "batch message"),
        Edge("worker", "top", "s3", "bottom", "Get step images", rad=0.15),
        Edge("worker", "left", "rtdb", "right", "cloudStepResults", rad=-0.20),
        Edge("rtdb", "right", "agg", "left", "events + cloud results", rad=-0.06),
        Edge("agg", "left", "judge05", "right", "write final score"),
        Edge("ecr", "left", "realtime", "right", "container image", rad=0.10),
        Edge("ecr", "left", "worker", "right", "container image", rad=-0.15),
        Edge("ecr", "left", "agg", "right", "container image", rad=-0.05),
        Edge("secrets", "left", "realtime", "right", "service account secret", rad=-0.12),
        Edge("secrets", "left", "worker", "right", "service account secret", rad=0.12),
        Edge("secrets", "left", "agg", "right", "service account secret", rad=0.20),
        Edge("realtime", "right", "cw", "top", "logs", rad=-0.10),
        Edge("collector", "right", "cw", "left", "logs", rad=0.08),
        Edge("worker", "right", "cw", "left", "logs", rad=-0.08),
        Edge("agg", "right", "cw", "bottom", "logs", rad=-0.15),
    ]

    boundaries = [
        Boundary("Firebase Platform", 4, 18, 44, 94, "#C2410C"),
        Boundary("Jetson Capture Layer", 58, 90, 36, 20, "#047857"),
        Boundary("AWS Cloud Services", 98, 18, 62, 94, "#1D4ED8"),
    ]

    render_diagram(
        "02_low_level_architecture.png",
        "Low-Level Architecture",
        "Detailed service map with runtime dependencies, data stores, and observability",
        nodes,
        edges,
        boundaries,
        size=(21, 12),
        xlim=(0, 165),
        ylim=(12, 114),
    )


def high_level_process() -> None:
    nodes = [
        Node("p1", "1. Room created\nand round starts", "firebase_hosting", 14, 50, group="firebase", w=18),
        Node("p2", "2. Firebase signals\nstart/timer", "firebase_rtdb", 34, 50, group="firebase", w=18),
        Node("p3", "3. Front/left capture\nnodes stream frames", "camera", 54, 50, group="edge", w=20),
        Node("p4", "4. Realtime API detects\nsteps and major errors", "ecs", 76, 50, group="aws", w=23),
        Node("p5", "5. Step images land in S3\nthen async minor checks", "s3", 100, 50, group="storage", w=23),
        Node("p6", "6. Aggregator combines\nmajor + minor deductions", "fargate", 124, 50, group="aws", w=24),
        Node("p7", "7. Judge05 and final score\nwritten to Firebase", "firebase_rtdb", 148, 50, group="firebase", w=24),
    ]

    edges = [
        Edge("p1", "right", "p2", "left"),
        Edge("p2", "right", "p3", "left"),
        Edge("p3", "right", "p4", "left"),
        Edge("p4", "right", "p5", "left"),
        Edge("p5", "right", "p6", "left"),
        Edge("p6", "right", "p7", "left"),
    ]

    render_diagram(
        "03_high_level_process.png",
        "High-Level Process Diagram",
        "End-to-end scoring lifecycle from round start to Judge05 publication",
        nodes,
        edges,
        [],
        size=(20, 6.5),
        xlim=(2, 160),
        ylim=(30, 64),
    )


def low_level_process() -> None:
    nodes = [
        Node("n1", "1. Web app creates room\n+ writes startSignal", "firebase_hosting", 18, 94, group="firebase", w=25),
        Node("n2", "2. Firebase deployment binding\nresolves currentRoomId", "firebase_rtdb", 18, 78, group="firebase", w=25),
        Node("n3", "3. Front/left capture nodes\nstart frame streaming", "camera", 46, 86, group="edge", w=26),
        Node("n4", "4. ALB routes /v1/frame\ninto realtime API tasks", "alb", 74, 94, group="aws", w=24),
        Node("n5", "5. Realtime API runs sequence model\nper view in memory", "ecs", 74, 78, group="aws", w=24),
        Node("n6", "6. Step capture image uploaded to S3", "s3", 102, 94, group="storage", w=24),
        Node("n7", "7. Realtime API writes\nmajor_error + step_capture", "firebase_rtdb", 102, 78, group="firebase", w=24),
        Node("n8", "8. S3 ObjectCreated invokes\ncollector Lambda", "lambda", 130, 94, group="aws", w=24),
        Node("n9", "9. Collector updates\nDynamoDB manifest", "dynamodb", 130, 78, group="storage", w=24),
        Node("n10", "10. If expected views exist,\ncollector sends SQS job", "sqs", 130, 62, group="aws", w=24),
        Node("n11", "11. Worker Lambda loads images\nand runs handwritten rules", "lambda", 102, 62, group="aws", w=24),
        Node("n12", "12. Worker writes cloudStepResults\n(minorErrorDetected, deduction)", "firebase_rtdb", 74, 62, group="firebase", w=26),
        Node("n13", "13. Aggregator waits for deviceScores\n+ cloudStepResults", "fargate", 46, 62, group="aws", w=26),
        Node("n14", "14. Aggregator writes finalJudgeScores\nand Judge05", "firebase_rtdb", 18, 62, group="firebase", w=25),
        Node("n15", "15. Mobile/web displays\nfinal AI score", "mobile", 18, 46, group="client", w=20),
    ]

    edges = [
        Edge("n1", "bottom", "n2", "top"),
        Edge("n2", "right", "n3", "left"),
        Edge("n3", "right", "n4", "left"),
        Edge("n4", "bottom", "n5", "top"),
        Edge("n5", "right", "n6", "left"),
        Edge("n5", "right", "n7", "left", rad=-0.10),
        Edge("n6", "right", "n8", "left"),
        Edge("n8", "bottom", "n9", "top"),
        Edge("n9", "bottom", "n10", "top"),
        Edge("n10", "left", "n11", "right"),
        Edge("n11", "left", "n12", "right"),
        Edge("n12", "left", "n13", "right"),
        Edge("n13", "left", "n14", "right"),
        Edge("n14", "bottom", "n15", "top"),
        Edge("n7", "left", "n13", "right", "major events", rad=-0.20),
    ]

    boundaries = [
        Boundary("", 6, 40, 132, 60, "#334155", alpha=0.03, linestyle="-"),
    ]

    render_diagram(
        "04_low_level_process.png",
        "Low-Level Process Diagram",
        "Step-by-step event flow with major and minor scoring paths",
        nodes,
        edges,
        boundaries,
        size=(21, 12),
        xlim=(4, 144),
        ylim=(40, 102),
    )


def aws_services_only() -> None:
    nodes = [
        Node("alb", "Application Load Balancer", "alb", 28, 88, group="aws", w=24),
        Node("realtime", "ECS Realtime API Service", "ecs", 56, 88, group="aws", w=24),
        Node("s3", "S3 Step Image Bucket", "s3", 28, 66, group="storage", w=22),
        Node("ddb", "DynamoDB Manifest", "dynamodb", 56, 66, group="storage", w=22),
        Node("collector", "Lambda Collector", "lambda", 84, 88, group="aws", w=20),
        Node("sqs", "SQS Minor Jobs Queue", "sqs", 84, 66, group="aws", w=22),
        Node("worker", "Lambda Minor Worker", "lambda", 84, 44, group="aws", w=22),
        Node("agg", "ECS Aggregator Service", "fargate", 56, 44, group="aws", w=24),
        Node("ecr", "Amazon ECR", "ecr", 28, 44, group="aws", w=20),
        Node("secrets", "Secrets Manager", "secrets_manager", 28, 22, group="aws", w=22),
        Node("cw", "CloudWatch Logs", "cloudwatch", 84, 22, group="aws", w=22),
    ]

    edges = [
        Edge("alb", "right", "realtime", "left", "/v1/frame"),
        Edge("realtime", "left", "s3", "top", "step images", rad=0.1),
        Edge("s3", "right", "collector", "left", "ObjectCreated"),
        Edge("collector", "left", "ddb", "right", "manifest update", rad=0.1),
        Edge("collector", "bottom", "sqs", "top", "enqueue job"),
        Edge("sqs", "bottom", "worker", "top", "event source"),
        Edge("worker", "left", "agg", "right", "cloudStepResults", rad=0.1),
        Edge("realtime", "bottom", "agg", "top", "major/device summaries", rad=-0.18),
        Edge("ecr", "right", "realtime", "left", "image"),
        Edge("ecr", "right", "worker", "left", "image", rad=-0.15),
        Edge("ecr", "right", "agg", "left", "image", rad=-0.05),
        Edge("secrets", "top", "realtime", "bottom", "firebase secret", rad=0.25),
        Edge("secrets", "right", "worker", "left", "firebase secret", rad=-0.12),
        Edge("secrets", "right", "agg", "left", "firebase secret"),
        Edge("realtime", "right", "cw", "top", "logs", rad=-0.1),
        Edge("collector", "bottom", "cw", "top", "logs", rad=0.05),
        Edge("worker", "bottom", "cw", "top", "logs", rad=-0.05),
        Edge("agg", "right", "cw", "left", "logs", rad=0.08),
    ]

    boundaries = [
        Boundary("AWS Services (Detailed View)", 10, 14, 86, 82, "#1D4ED8"),
    ]

    render_diagram(
        "05_aws_services_only.png",
        "AWS Services Diagram",
        "All AWS runtime components used by the poomsae realtime + minor scoring pipeline",
        nodes,
        edges,
        boundaries,
        size=(16, 10),
        xlim=(8, 100),
        ylim=(12, 100),
    )


def component_firebase_platform() -> None:
    nodes = [
        Node("hosting", "Firebase Hosting\n(Web App)", "firebase_hosting", 16, 74, group="firebase"),
        Node("mobile", "Mobile App", "mobile", 36, 74, group="client"),
        Node("auth", "Firebase Auth", "firebase_auth", 16, 52, group="firebase"),
        Node("rtdb", "Realtime Database\nsignals/events/scores", "firebase_rtdb", 36, 52, group="firebase", w=22),
        Node("judge", "Judge05 + finalJudgeScores", "firebase_rtdb", 26, 28, group="firebase", w=24),
    ]
    edges = [
        Edge("hosting", "right", "rtdb", "left", "room controls"),
        Edge("mobile", "bottom", "rtdb", "top", "judge inputs"),
        Edge("auth", "right", "hosting", "left", "identity"),
        Edge("rtdb", "bottom", "judge", "top", "score writes"),
        Edge("judge", "top", "mobile", "bottom", "score display", rad=0.1),
    ]
    boundaries = [Boundary("", 6, 18, 42, 66, "#C2410C")]
    render_diagram(
        "06_component_firebase_platform.png",
        "Component Diagram: Firebase Platform",
        "Control/state backbone for web, mobile, and final score publishing",
        nodes,
        edges,
        boundaries,
        size=(10, 7.2),
        xlim=(4, 52),
        ylim=(16, 86),
    )


def component_capture_nodes() -> None:
    nodes = [
        Node("binding", "Firebase Binding\ncurrentRoomId", "firebase_rtdb", 18, 70, group="firebase", w=22),
        Node("front", "Front Capture Node\n(capture_node)", "camera", 46, 78, group="edge", w=24),
        Node("left", "Left Capture Node\n(capture_node)", "camera", 46, 58, group="edge", w=24),
        Node("alb", "AWS Realtime API Endpoint\n(ALB)", "alb", 76, 68, group="aws", w=26),
        Node("hb", "Device Heartbeat +\nstatus to Firebase", "firebase_rtdb", 18, 44, group="firebase", w=22),
    ]
    edges = [
        Edge("binding", "right", "front", "left", "subscribe"),
        Edge("binding", "right", "left", "left", "subscribe", rad=-0.1),
        Edge("front", "right", "alb", "left", "frames"),
        Edge("left", "right", "alb", "left", "frames", rad=-0.12),
        Edge("front", "left", "hb", "right", "heartbeat", rad=0.14),
        Edge("left", "left", "hb", "right", "heartbeat", rad=-0.15),
    ]
    boundaries = [Boundary("", 8, 34, 74, 52, "#047857")]
    render_diagram(
        "07_component_capture_nodes.png",
        "Component Diagram: Jetson Capture Nodes",
        "Front and left edge capture services forwarding frames to AWS",
        nodes,
        edges,
        boundaries,
        size=(12, 7),
        xlim=(6, 86),
        ylim=(32, 88),
    )


def component_realtime_api() -> None:
    nodes = [
        Node("alb", "ALB /v1/frame", "alb", 16, 72, group="aws", w=20),
        Node("realtime", "Realtime API Service\n(ECS Fargate)", "ecs", 44, 72, group="aws", w=24),
        Node("model", "Sequence Model\n(front + left)", "fargate", 44, 52, group="aws", w=24),
        Node("s3", "S3 step images", "s3", 74, 72, group="storage", w=20),
        Node("events", "Firebase events\nstep_capture/major_error", "firebase_rtdb", 74, 52, group="firebase", w=24),
        Node("cw", "CloudWatch Logs", "cloudwatch", 44, 32, group="aws", w=20),
        Node("secrets", "Secrets Manager\nFirebase JSON", "secrets_manager", 16, 32, group="aws", w=22),
    ]
    edges = [
        Edge("alb", "right", "realtime", "left", "frames"),
        Edge("realtime", "bottom", "model", "top", "in-memory inference"),
        Edge("model", "right", "s3", "left", "step JPG"),
        Edge("model", "right", "events", "left", "major/step events", rad=-0.12),
        Edge("realtime", "bottom", "cw", "top", "logs"),
        Edge("secrets", "right", "realtime", "left", "credentials", rad=0.1),
    ]
    boundaries = [Boundary("", 6, 24, 76, 56, "#1D4ED8")]
    render_diagram(
        "08_component_realtime_api.png",
        "Component Diagram: AWS Realtime API",
        "Realtime sequence detection and event publishing path",
        nodes,
        edges,
        boundaries,
        size=(12, 7),
        xlim=(4, 86),
        ylim=(22, 82),
    )


def component_minor_async() -> None:
    nodes = [
        Node("s3", "S3 step images", "s3", 16, 72, group="storage", w=22),
        Node("collector", "Collector Lambda", "lambda", 42, 72, group="aws", w=22),
        Node("ddb", "DynamoDB manifest", "dynamodb", 68, 72, group="storage", w=22),
        Node("sqs", "SQS queue", "sqs", 42, 52, group="aws", w=20),
        Node("worker", "Minor Worker Lambda", "lambda", 68, 52, group="aws", w=22),
        Node("rules", "Handwritten rules\n(front thresholds)", "fargate", 68, 34, group="aws", w=22),
        Node("firebase", "cloudStepResults\n(minorErrorDetected)", "firebase_rtdb", 16, 34, group="firebase", w=24),
    ]
    edges = [
        Edge("s3", "right", "collector", "left", "ObjectCreated"),
        Edge("collector", "right", "ddb", "left", "upsert stepKey"),
        Edge("collector", "bottom", "sqs", "top", "queue when views ready"),
        Edge("sqs", "right", "worker", "left", "event"),
        Edge("worker", "bottom", "rules", "top", "evaluate step"),
        Edge("rules", "left", "firebase", "right", "write deductions"),
        Edge("worker", "top", "s3", "bottom", "read images", rad=0.1),
    ]
    boundaries = [Boundary("", 6, 24, 74, 56, "#1D4ED8")]
    render_diagram(
        "09_component_minor_async_pipeline.png",
        "Component Diagram: Async Minor Pipeline",
        "S3-triggered rule evaluation and minor deduction output",
        nodes,
        edges,
        boundaries,
        size=(12, 7),
        xlim=(4, 84),
        ylim=(22, 82),
    )


def component_aggregator() -> None:
    nodes = [
        Node("events", "Firebase events +\ndeviceScores", "firebase_rtdb", 16, 74, group="firebase", w=24),
        Node("cloud", "Firebase cloudStepResults", "firebase_rtdb", 16, 54, group="firebase", w=24),
        Node("agg", "Poomsae AI Aggregator\n(ECS Fargate)", "fargate", 46, 64, group="aws", w=24),
        Node("formula", "Score formula:\nbase - major - minor", "aws_general", 46, 44, group="process", w=24),
        Node("final", "finalJudgeScores", "firebase_rtdb", 76, 74, group="firebase", w=22),
        Node("judge", "Judge05 path\npoomsae1_left / poomsae2_right", "firebase_rtdb", 76, 54, group="firebase", w=26),
        Node("cw", "CloudWatch Logs", "cloudwatch", 46, 24, group="aws", w=20),
    ]
    edges = [
        Edge("events", "right", "agg", "left", "major units + timing"),
        Edge("cloud", "right", "agg", "left", "minor deductions", rad=-0.12),
        Edge("agg", "bottom", "formula", "top", "compute"),
        Edge("formula", "right", "final", "left", "write summary", rad=0.1),
        Edge("formula", "right", "judge", "left", "write official score", rad=-0.1),
        Edge("agg", "bottom", "cw", "top", "logs"),
    ]
    boundaries = [Boundary("", 6, 16, 76, 66, "#1D4ED8")]
    render_diagram(
        "10_component_final_aggregator.png",
        "Component Diagram: Final Aggregator",
        "Combines major and minor results and publishes Judge05",
        nodes,
        edges,
        boundaries,
        size=(12, 7),
        xlim=(4, 86),
        ylim=(14, 84),
    )


def write_index() -> None:
    index_path = OUT_DIR / "README.md"
    content = """# Architecture Diagram Pack

Generated diagrams for the Taekwondo Poomsae scoring system.

## Core Diagrams

1. `01_high_level_architecture.png`
2. `02_low_level_architecture.png`
3. `03_high_level_process.png`
4. `04_low_level_process.png`
5. `05_aws_services_only.png`

## Main Component Diagrams

- `06_component_firebase_platform.png`
- `07_component_capture_nodes.png`
- `08_component_realtime_api.png`
- `09_component_minor_async_pipeline.png`
- `10_component_final_aggregator.png`
"""
    index_path.write_text(content, encoding="utf-8")


def main() -> None:
    _ensure_assets()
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
