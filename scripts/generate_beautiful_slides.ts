import fs from "node:fs";
import path from "node:path";
import PptxGenJSImport from "pptxgenjs";

const ROOT = process.cwd();
const PptxGenJS = PptxGenJSImport as unknown as { new (): any };

const OUT_DIR = path.join(ROOT, "docs", "presentations");
const OUT_FILE = path.join(OUT_DIR, "taekwondo_scoring_system_beautiful_ts.pptx");
const PREVIEW_DIR = path.join(OUT_DIR, "pdf_preview");
const DIAGRAM_DIR = path.join(ROOT, "docs", "architecture", "professional_diagrams");

const ASSETS = {
  cover: path.join(PREVIEW_DIR, "page_1_hires.png"),
  intro: path.join(PREVIEW_DIR, "page_3_hires.png"),
  highLevelArch: path.join(DIAGRAM_DIR, "01_high_level_architecture.png"),
  lowLevelArch: path.join(DIAGRAM_DIR, "02_low_level_architecture.png"),
  highLevelProcess: path.join(DIAGRAM_DIR, "03_high_level_process.png"),
  lowLevelProcess: path.join(DIAGRAM_DIR, "04_low_level_process.png"),
  aws: path.join(DIAGRAM_DIR, "05_aws_services_only.png"),
  firebase: path.join(DIAGRAM_DIR, "06_component_firebase_platform.png"),
  capture: path.join(DIAGRAM_DIR, "07_component_capture_nodes.png"),
  realtimeApi: path.join(DIAGRAM_DIR, "08_component_realtime_api.png"),
  minor: path.join(DIAGRAM_DIR, "09_component_minor_async_pipeline.png"),
  aggregator: path.join(DIAGRAM_DIR, "10_component_final_aggregator.png"),
};

const COLORS = {
  bg: "0A1633",
  bg2: "102452",
  ink: "F7FAFF",
  muted: "C8D4F2",
  faint: "93A8D5",
  orange: "F59E0B",
  blue: "4C7DFF",
  green: "20C997",
  purple: "7B61FF",
  pink: "E85D9F",
  panel: "11244C",
  panelAlt: "0F1F43",
  card: "F8FAFC",
  cardStroke: "D9E3F8",
  darkText: "10203A",
  softShadow: "06101F",
};

const SLIDE = {
  w: 13.333,
  h: 7.5,
};

type SlideLike = any;
type ShapeName = "rect" | "ellipse" | "roundRect" | "line";

const SHAPE: Record<ShapeName, ShapeName> = {
  rect: "rect",
  ellipse: "ellipse",
  roundRect: "roundRect",
  line: "line",
};

function ensureAssets() {
  Object.entries(ASSETS).forEach(([name, file]) => {
    if (!fs.existsSync(file)) {
      throw new Error(`Missing asset "${name}": ${file}`);
    }
  });
  fs.mkdirSync(OUT_DIR, { recursive: true });
}

function addFullBleedImage(slide: SlideLike, imagePath: string) {
  slide.addImage({
    path: imagePath,
    x: 0,
    y: 0,
    w: SLIDE.w,
    h: SLIDE.h,
    sizing: { type: "cover", x: 0, y: 0, w: SLIDE.w, h: SLIDE.h },
  });
}

function addDarkBackground(slide: SlideLike) {
  slide.background = { color: COLORS.bg };
  slide.addShape(SHAPE.rect, {
    x: 0,
    y: 0,
    w: SLIDE.w,
    h: SLIDE.h,
    line: { color: COLORS.bg, transparency: 100 },
    fill: { color: COLORS.bg },
  });

  slide.addShape(SHAPE.ellipse, {
    x: -0.9,
    y: 5.9,
    w: 4.8,
    h: 2.0,
    line: { color: COLORS.blue, transparency: 100 },
    fill: { color: COLORS.blue, transparency: 72 },
  });
  slide.addShape(SHAPE.ellipse, {
    x: 9.3,
    y: -0.7,
    w: 4.8,
    h: 2.4,
    line: { color: COLORS.purple, transparency: 100 },
    fill: { color: COLORS.purple, transparency: 82 },
  });
  slide.addShape(SHAPE.roundRect, {
    x: 6.2,
    y: 0.55,
    w: 3.0,
    h: 0.75,
    rotate: -14,
    line: { color: COLORS.blue, transparency: 100 },
    fill: { color: COLORS.blue, transparency: 90 },
  });
}

function addFooter(slide: SlideLike, pageNo: number, label = "Taekwondo Poomsae · AI Scoring System") {
  slide.addText(label, {
    x: 0.65,
    y: 7.08,
    w: 5.6,
    h: 0.22,
    fontFace: "Aptos",
    fontSize: 9,
    color: COLORS.faint,
    margin: 0,
  });
  slide.addText(String(pageNo).padStart(2, "0"), {
    x: 12.15,
    y: 7.02,
    w: 0.5,
    h: 0.24,
    fontFace: "Aptos",
    fontSize: 9,
    bold: true,
    align: "right",
    color: COLORS.faint,
    margin: 0,
  });
}

function addKicker(slide: SlideLike, text: string, x = 0.72, y = 0.52, color = COLORS.orange) {
  slide.addShape(SHAPE.roundRect, {
    x,
    y,
    w: Math.max(1.25, text.length * 0.065 + 0.42),
    h: 0.32,
    line: { color, transparency: 100 },
    fill: { color, transparency: 10 },
    radius: 0.14,
  });
  slide.addText(text.toUpperCase(), {
    x: x + 0.14,
    y: y + 0.04,
    w: Math.max(1.0, text.length * 0.065),
    h: 0.2,
    fontFace: "Aptos",
    fontSize: 8.5,
    bold: true,
    color,
    margin: 0,
  });
}

function addHeader(slide: SlideLike, title: string, subtitle: string, kicker?: string) {
  addDarkBackground(slide);
  if (kicker) addKicker(slide, kicker);

  slide.addText(title, {
    x: 0.7,
    y: 0.72,
    w: 10.5,
    h: 0.55,
    fontFace: "Aptos Display",
    fontSize: 26,
    bold: true,
    color: COLORS.ink,
    margin: 0,
  });

  slide.addText(subtitle, {
    x: 0.7,
    y: 1.25,
    w: 11.4,
    h: 0.35,
    fontFace: "Aptos",
    fontSize: 12,
    color: COLORS.muted,
    margin: 0,
  });

  slide.addShape(SHAPE.line, {
    x: 0.7,
    y: 1.62,
    w: 1.95,
    h: 0,
    line: { color: COLORS.orange, pt: 1.8 },
  });
}

function addPanel(slide: SlideLike, x: number, y: number, w: number, h: number, fill = COLORS.panel, transparency = 16) {
  slide.addShape(SHAPE.roundRect, {
    x: x + 0.08,
    y: y + 0.08,
    w,
    h,
    radius: 0.16,
    line: { color: COLORS.softShadow, transparency: 100 },
    fill: { color: COLORS.softShadow, transparency: 76 },
  });
  slide.addShape(SHAPE.roundRect, {
    x,
    y,
    w,
    h,
    radius: 0.16,
    line: { color: COLORS.blue, transparency: 82, pt: 1 },
    fill: { color: fill, transparency },
  });
}

function addLightCard(slide: SlideLike, x: number, y: number, w: number, h: number) {
  slide.addShape(SHAPE.roundRect, {
    x: x + 0.06,
    y: y + 0.06,
    w,
    h,
    radius: 0.16,
    line: { color: "A9B7D2", transparency: 100 },
    fill: { color: "071225", transparency: 76 },
  });
  slide.addShape(SHAPE.roundRect, {
    x,
    y,
    w,
    h,
    radius: 0.16,
    line: { color: COLORS.cardStroke, pt: 1 },
    fill: { color: COLORS.card },
  });
}

function addDiagramCard(
  slide: SlideLike,
  imagePath: string,
  x: number,
  y: number,
  w: number,
  h: number,
  caption?: string,
) {
  addLightCard(slide, x, y, w, h);
  slide.addImage({
    path: imagePath,
    sizing: {
      type: "contain",
      x: x + 0.12,
      y: y + 0.12,
      w: w - 0.24,
      h: h - (caption ? 0.5 : 0.24),
    },
  });

  if (caption) {
    slide.addText(caption, {
      x: x + 0.18,
      y: y + h - 0.32,
      w: w - 0.36,
      h: 0.18,
      fontFace: "Aptos",
      fontSize: 8.5,
      italic: true,
      color: "5B6D91",
      align: "center",
      margin: 0,
    });
  }
}

function addBulletPanel(slide: SlideLike, title: string, bullets: string[], x: number, y: number, w: number, h: number, accent = COLORS.orange) {
  addPanel(slide, x, y, w, h, COLORS.panelAlt, 8);
  addKicker(slide, title, x + 0.2, y + 0.18, accent);
  bullets.forEach((bullet, idx) => {
    slide.addShape(SHAPE.roundRect, {
      x: x + 0.22,
      y: y + 0.78 + idx * 0.56,
      w: 0.12,
      h: 0.12,
      radius: 0.06,
      line: { color: accent, transparency: 100 },
      fill: { color: accent },
    });
    slide.addText(bullet, {
      x: x + 0.42,
      y: y + 0.67 + idx * 0.56,
      w: w - 0.58,
      h: 0.34,
      fontFace: "Aptos",
      fontSize: 10.5,
      color: COLORS.ink,
      margin: 0,
      breakLine: false,
    });
  });
}

function addMiniStat(slide: SlideLike, title: string, body: string, x: number, y: number, w: number, accent: string) {
  slide.addShape(SHAPE.roundRect, {
    x,
    y,
    w,
    h: 0.88,
    radius: 0.12,
    line: { color: accent, transparency: 70, pt: 1 },
    fill: { color: COLORS.panelAlt, transparency: 6 },
  });
  slide.addText(title, {
    x: x + 0.16,
    y: y + 0.1,
    w: w - 0.24,
    h: 0.18,
    fontFace: "Aptos",
    fontSize: 9,
    bold: true,
    color: accent,
    margin: 0,
  });
  slide.addText(body, {
    x: x + 0.16,
    y: y + 0.32,
    w: w - 0.24,
    h: 0.36,
    fontFace: "Aptos",
    fontSize: 10.5,
    color: COLORS.ink,
    margin: 0,
  });
}

function addTwoColumnAgenda(slide: SlideLike) {
  addHeader(slide, "Table of Contents", "Technical storyline aligned to your sample presentation theme", "Presentation Flow");

  const leftItems = [
    "Introduction & Motivation",
    "System Architecture",
    "Detailed Service Wiring",
    "Realtime Scoring Flow",
  ];
  const rightItems = [
    "AWS Runtime Components",
    "Firebase & Edge Coordination",
    "Minor Scoring Pipeline",
    "Final Score Aggregation",
  ];

  addPanel(slide, 0.78, 1.95, 5.65, 4.65, COLORS.panel, 10);
  addPanel(slide, 6.9, 1.95, 5.65, 4.65, COLORS.panel, 10);

  slide.addText("Core Narrative", {
    x: 1.1,
    y: 2.18,
    w: 2.4,
    h: 0.3,
    fontFace: "Aptos Display",
    fontSize: 18,
    bold: true,
    color: COLORS.ink,
    margin: 0,
  });
  slide.addText("Deep Dives", {
    x: 7.2,
    y: 2.18,
    w: 2.1,
    h: 0.3,
    fontFace: "Aptos Display",
    fontSize: 18,
    bold: true,
    color: COLORS.ink,
    margin: 0,
  });

  leftItems.forEach((item, idx) => {
    slide.addText(`0${idx + 1}`, {
      x: 1.1,
      y: 2.7 + idx * 0.8,
      w: 0.42,
      h: 0.3,
      fontFace: "Aptos",
      fontSize: 11,
      bold: true,
      color: COLORS.orange,
      margin: 0,
    });
    slide.addText(item, {
      x: 1.6,
      y: 2.64 + idx * 0.8,
      w: 4.35,
      h: 0.36,
      fontFace: "Aptos",
      fontSize: 19,
      color: COLORS.ink,
      margin: 0,
    });
  });

  rightItems.forEach((item, idx) => {
    slide.addText(`0${idx + 5}`, {
      x: 7.2,
      y: 2.7 + idx * 0.8,
      w: 0.42,
      h: 0.3,
      fontFace: "Aptos",
      fontSize: 11,
      bold: true,
      color: COLORS.blue,
      margin: 0,
    });
    slide.addText(item, {
      x: 7.7,
      y: 2.64 + idx * 0.8,
      w: 4.35,
      h: 0.36,
      fontFace: "Aptos",
      fontSize: 19,
      color: COLORS.ink,
      margin: 0,
    });
  });

  slide.addText("Realtime major detection stays on the hot path, while minor deductions run asynchronously and merge back into Firebase for final Judge05 publication.", {
    x: 0.92,
    y: 6.72,
    w: 11.4,
    h: 0.34,
    fontFace: "Aptos",
    fontSize: 11,
    italic: true,
    color: COLORS.muted,
    margin: 0,
  });
}

function addClosingSlide(slide: SlideLike) {
  addHeader(slide, "Key Takeaways", "A clearer architecture story, now presented in the same visual family as your sample deck", "Summary");

  addPanel(slide, 0.78, 1.95, 12.0, 4.8, COLORS.panel, 8);

  const items = [
    ["Realtime major detection", "Hot-path inference stays fast through Jetson -> ALB -> ECS processing."],
    ["Async minor scoring", "S3, DynamoDB, SQS, and Lambda evaluate step-level minor deductions without blocking the live flow."],
    ["Firebase as control plane", "Room binding, judge input, device state, cloudStepResults, and finalJudgeScores stay synchronized."],
    ["Operator-ready output", "Aggregator publishes Judge05 and final AI score back to the live scoreboard with traceable inputs."],
  ];

  items.forEach(([title, body], idx) => {
    addMiniStat(slide, title, body, 1.05 + (idx % 2) * 5.85, 2.3 + Math.floor(idx / 2) * 1.35, 5.2, idx % 2 === 0 ? COLORS.orange : COLORS.blue);
  });

  slide.addText("Next step: continue refining thresholds, validate against referee ground truth, and package the demo-ready architecture story for review.", {
    x: 1.05,
    y: 5.4,
    w: 10.9,
    h: 0.45,
    fontFace: "Aptos",
    fontSize: 16,
    color: COLORS.ink,
    italic: true,
    margin: 0,
  });
}

async function buildDeck() {
  ensureAssets();

  const pptx = new PptxGenJS();
  pptx.layout = "LAYOUT_WIDE";
  pptx.author = "OpenAI Codex";
  pptx.company = "University Project";
  pptx.subject = "Taekwondo Poomsae AI Scoring System";
  pptx.title = "Taekwondo Live Scoring System";
  pptx.lang = "en-US";
  pptx.theme = {
    headFontFace: "Aptos Display",
    bodyFontFace: "Aptos",
    lang: "en-US",
  };

  let slide = pptx.addSlide();
  addFullBleedImage(slide, ASSETS.cover);

  slide = pptx.addSlide();
  addTwoColumnAgenda(slide);
  addFooter(slide, 2);

  slide = pptx.addSlide();
  addFullBleedImage(slide, ASSETS.intro);

  slide = pptx.addSlide();
  addHeader(slide, "System Architecture Overview", "High-level control, edge capture, and cloud scoring layers at a glance", "Architecture");
  addDiagramCard(slide, ASSETS.highLevelArch, 0.75, 1.95, 8.7, 4.95, "High-level architecture with Firebase, Jetson, and AWS zones.");
  addBulletPanel(
    slide,
    "Why this matters",
    [
      "Firebase acts as the coordination and score publication layer.",
      "Jetson devices keep frame capture lightweight and room-aware.",
      "AWS separates realtime major detection from async minor checks.",
      "The aggregator closes the loop by publishing Judge05 and final AI score.",
    ],
    9.75,
    2.05,
    2.8,
    3.35,
    COLORS.orange,
  );
  addMiniStat(slide, "Hot path", "Frames go Jetson -> ALB -> Realtime API.", 9.75, 5.65, 2.8, COLORS.blue);
  addMiniStat(slide, "Async path", "Step images trigger minor deduction logic.", 9.75, 6.6, 2.8, COLORS.purple);
  addFooter(slide, 4);

  slide = pptx.addSlide();
  addHeader(slide, "Detailed Service Architecture", "Service-level wiring across Firebase, edge devices, compute, storage, and observability", "Topology");
  addDiagramCard(slide, ASSETS.lowLevelArch, 0.72, 1.78, 12.0, 4.9, "Low-level view of runtime dependencies and data stores.");
  addMiniStat(slide, "Realtime API", "Consumes frames, detects steps, writes major events and step images.", 0.88, 6.78, 3.75, COLORS.orange);
  addMiniStat(slide, "Minor pipeline", "Collector, manifest, queue, and worker coordinate async minor deductions.", 4.82, 6.78, 4.0, COLORS.blue);
  addMiniStat(slide, "Platform services", "ECR, Secrets Manager, and CloudWatch keep deployment and ops manageable.", 9.05, 6.78, 3.45, COLORS.green);
  addFooter(slide, 5);

  slide = pptx.addSlide();
  addHeader(slide, "Realtime Scoring Flow", "The clean operator-to-score lifecycle before zooming into lower-level orchestration", "Flow");
  addDiagramCard(slide, ASSETS.highLevelProcess, 0.86, 2.05, 8.6, 4.5, "High-level process from round start to final AI score publication.");
  addBulletPanel(
    slide,
    "Flow Summary",
    [
      "Operator starts the room and Firebase broadcasts start signals.",
      "Capture nodes stream frames continuously to the cloud runtime.",
      "Major errors are detected in realtime and step images are captured.",
      "Async deductions merge back before finalJudgeScores is written.",
    ],
    9.78,
    2.12,
    2.65,
    4.05,
    COLORS.blue,
  );
  addFooter(slide, 6);

  slide = pptx.addSlide();
  addHeader(slide, "Low-Level Process Diagram", "Every event trigger, data write, and merge step that shapes the final score", "Runtime");
  addDiagramCard(slide, ASSETS.lowLevelProcess, 0.62, 1.88, 12.1, 5.2, "Detailed event-driven process with dedicated realtime, async minor, and final scoring lanes.");
  addFooter(slide, 7);

  slide = pptx.addSlide();
  addHeader(slide, "AWS Services Diagram", "A cloud-only view of ingress, storage, compute, support services, and score aggregation", "AWS");
  addDiagramCard(slide, ASSETS.aws, 0.78, 1.88, 8.85, 5.05, "All AWS runtime components used by the scoring pipeline.");
  addBulletPanel(
    slide,
    "Service Roles",
    [
      "ALB and ECS Realtime API form the ingestion and inference layer.",
      "S3, DynamoDB, SQS, and Lambda support async minor evaluation.",
      "ECS Aggregator merges major and minor outputs before publication.",
      "ECR, Secrets Manager, and CloudWatch support deployment and observability.",
    ],
    9.85,
    2.05,
    2.5,
    4.55,
    COLORS.orange,
  );
  addFooter(slide, 8);

  slide = pptx.addSlide();
  addHeader(slide, "Firebase and Edge Coordination", "The control plane and capture layer that make the scoring pipeline competition-ready", "Platform");
  addDiagramCard(slide, ASSETS.firebase, 0.78, 1.9, 5.95, 4.9, "Firebase Hosting, Auth, and Realtime Database.");
  addDiagramCard(slide, ASSETS.capture, 6.6, 1.9, 5.95, 4.9, "Jetson capture nodes and ALB endpoint mapping.");
  addMiniStat(slide, "Control plane", "Firebase keeps room state, judge inputs, and score outputs synchronized.", 0.92, 6.86, 5.45, COLORS.orange);
  addMiniStat(slide, "Edge layer", "Front and left Jetsons stay thin, streaming-focused, and easy to operate.", 6.74, 6.86, 5.45, COLORS.green);
  addFooter(slide, 9);

  slide = pptx.addSlide();
  addHeader(slide, "Inference and Minor Scoring Components", "The hot path and the async path are separated for speed, reliability, and clarity", "Deep Dive");
  addDiagramCard(slide, ASSETS.realtimeApi, 0.78, 1.9, 5.95, 4.9, "Realtime API: frame ingestion, sequence model, step capture, and event writes.");
  addDiagramCard(slide, ASSETS.minor, 6.6, 1.9, 5.95, 4.9, "Minor pipeline: object events, manifest tracking, queueing, and worker deductions.");
  addMiniStat(slide, "Hot path goal", "Keep major-error detection responsive and predictable during performance.", 0.92, 6.86, 5.45, COLORS.blue);
  addMiniStat(slide, "Async goal", "Wait for the right step images before applying rule-based minor deductions.", 6.74, 6.86, 5.45, COLORS.purple);
  addFooter(slide, 10);

  slide = pptx.addSlide();
  addHeader(slide, "Final Aggregation and Judge05 Publishing", "Where judge inputs, major detections, and minor deductions become the final AI-assisted score", "Scoring");
  addDiagramCard(slide, ASSETS.aggregator, 0.78, 1.92, 8.15, 4.95, "Aggregator inputs, score formula, and final Firebase outputs.");
  addBulletPanel(
    slide,
    "Score Logic",
    [
      "Read device scores, major events, and cloudStepResults.",
      "Apply score formula: base score minus major and minor deductions.",
      "Write finalJudgeScores for the scoreboard and Judge05 for official output.",
      "Keep the path observable and traceable for reviews and demos.",
    ],
    9.25,
    2.1,
    3.0,
    4.35,
    COLORS.orange,
  );
  addMiniStat(slide, "Output", "Judge05 + finalJudgeScores are published back to Firebase.", 9.25, 6.6, 3.0, COLORS.blue);
  addFooter(slide, 11);

  slide = pptx.addSlide();
  addClosingSlide(slide);
  addFooter(slide, 12);

  await pptx.writeFile({ fileName: OUT_FILE });
  console.log(OUT_FILE);
}

buildDeck().catch((error) => {
  console.error(error);
  process.exit(1);
});
