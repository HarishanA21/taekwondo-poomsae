import fs from "node:fs";
import path from "node:path";
import PptxGenJSImport from "pptxgenjs";

const ROOT = process.cwd();
const PptxGenJS = PptxGenJSImport as unknown as { new (): any };

const OUT_DIR = path.join(ROOT, "docs", "presentations");
const OUT_FILE = path.join(OUT_DIR, "taekwondo_scoring_system_sample_theme_v2.pptx");
const PDF_PREVIEW_DIR = path.join(OUT_DIR, "pdf_preview", "full_pdf");
const DIAGRAM_DIR = path.join(ROOT, "docs", "architecture", "professional_diagrams");

const ASSETS = {
  cover: path.join(PDF_PREVIEW_DIR, "page_01.png"),
  thankYou: path.join(PDF_PREVIEW_DIR, "page_18.png"),
  highLevel: path.join(DIAGRAM_DIR, "01_high_level_architecture.png"),
  lowLevelArch: path.join(DIAGRAM_DIR, "02_low_level_architecture.png"),
  lowLevelProcess: path.join(DIAGRAM_DIR, "04_low_level_process.png"),
  aws: path.join(DIAGRAM_DIR, "05_aws_services_only.png"),
  aggregator: path.join(DIAGRAM_DIR, "10_component_final_aggregator.png"),
};

const C = {
  bg: "122861",
  bgDeep: "0B1741",
  bgAlt: "163A82",
  white: "F9FBFF",
  text: "E8EEFF",
  muted: "C3D2F4",
  line: "4EB6FF",
  cyan: "24D7FF",
  blue: "3D7BFF",
  purple: "8C63FF",
  orange: "FFAA17",
  red: "FF5E68",
  teal: "1DD4D4",
  panel: "1A245D",
  panel2: "161E53",
  soft: "31498D",
  darkText: "10213E",
};

const SLIDE = { w: 13.333, h: 7.5 };
type SlideLike = any;

function ensureAssets() {
  fs.mkdirSync(OUT_DIR, { recursive: true });
  for (const [name, file] of Object.entries(ASSETS)) {
    if (!fs.existsSync(file)) {
      throw new Error(`Missing asset "${name}": ${file}`);
    }
  }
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

function addThemeBackground(slide: SlideLike) {
  slide.background = { color: C.bg };
  slide.addShape("rect", {
    x: 0,
    y: 0,
    w: SLIDE.w,
    h: SLIDE.h,
    line: { color: C.bg, transparency: 100 },
    fill: { color: C.bg },
  });

  slide.addShape("ellipse", {
    x: -1.8,
    y: 5.8,
    w: 6.2,
    h: 2.0,
    line: { color: C.cyan, transparency: 100 },
    fill: { color: C.cyan, transparency: 88 },
  });
  slide.addShape("ellipse", {
    x: 7.7,
    y: -0.4,
    w: 5.0,
    h: 2.4,
    line: { color: C.purple, transparency: 100 },
    fill: { color: C.purple, transparency: 86 },
  });
  slide.addShape("ellipse", {
    x: -0.4,
    y: 4.9,
    w: 7.0,
    h: 1.9,
    line: { color: C.blue, transparency: 100 },
    fill: { color: C.blue, transparency: 84 },
  });
  slide.addShape("ellipse", {
    x: 4.2,
    y: 5.4,
    w: 8.0,
    h: 2.2,
    line: { color: C.teal, transparency: 100 },
    fill: { color: C.teal, transparency: 92 },
  });

  const circuitLines = [
    [11.4, 0.32, 12.6, 0.32],
    [11.6, 0.52, 12.95, 0.52],
    [11.8, 0.72, 13.05, 0.72],
    [11.95, 0.92, 12.8, 0.92],
  ];
  for (const [x1, y1, x2, y2] of circuitLines) {
    slide.addShape("line", {
      x: x1,
      y: y1,
      w: x2 - x1,
      h: y2 - y1,
      line: { color: C.line, pt: 1.3 },
    });
  }
  for (const [x, y] of [[11.65, 0.32], [12.25, 0.32], [12.75, 0.52], [12.05, 0.72], [12.55, 0.92]]) {
    slide.addShape("ellipse", {
      x: x - 0.03,
      y: y - 0.03,
      w: 0.06,
      h: 0.06,
      line: { color: C.line, transparency: 100 },
      fill: { color: C.line },
    });
  }
}

function addTitle(slide: SlideLike, title: string, subtitle?: string, accent = C.white) {
  slide.addText(title, {
    x: 0.7,
    y: 0.35,
    w: 7.8,
    h: 0.72,
    fontFace: "Aptos Display",
    fontSize: 30,
    bold: true,
    color: accent,
    margin: 0,
  });
  slide.addShape("line", {
    x: 0.74,
    y: 1.06,
    w: 3.0,
    h: 0,
    line: { color: C.line, pt: 1.8 },
  });
  if (subtitle) {
    slide.addText(subtitle, {
      x: 0.7,
      y: 1.14,
      w: 11.2,
      h: 0.34,
      fontFace: "Aptos",
      fontSize: 13,
      color: C.muted,
      margin: 0,
    });
  }
}

function addFooter(slide: SlideLike, pageNo: number) {
  slide.addText("Official Firebase and AWS service diagrams · Sample-theme rebuild", {
    x: 8.7,
    y: 7.06,
    w: 4.0,
    h: 0.18,
    fontFace: "Aptos",
    fontSize: 8.5,
    color: "D7E2FF",
    align: "right",
    margin: 0,
  });
  slide.addText(String(pageNo).padStart(2, "0"), {
    x: 12.5,
    y: 7.03,
    w: 0.35,
    h: 0.18,
    fontFace: "Aptos",
    fontSize: 8.5,
    bold: true,
    color: "D7E2FF",
    align: "right",
    margin: 0,
  });
}

function addInfoCard(
  slide: SlideLike,
  opts: { x: number; y: number; w: number; h: number; title: string; body: string; accent: string },
) {
  const { x, y, w, h, title, body, accent } = opts;
  slide.addShape("rect", {
    x,
    y,
    w,
    h,
    line: { color: accent, pt: 1.2 },
    fill: { color: C.panel, transparency: 8 },
  });
  slide.addShape("rect", {
    x,
    y,
    w: 0.08,
    h,
    line: { color: accent, transparency: 100 },
    fill: { color: accent },
  });
  slide.addText(title, {
    x: x + 0.22,
    y: y + 0.22,
    w: w - 0.36,
    h: 0.28,
    fontFace: "Aptos",
    fontSize: 13,
    bold: true,
    color: accent,
    margin: 0,
  });
  slide.addText(body, {
    x: x + 0.22,
    y: y + 0.62,
    w: w - 0.36,
    h: h - 0.82,
    fontFace: "Aptos",
    fontSize: 11.4,
    color: C.text,
    valign: "mid",
    margin: 0,
    breakLine: false,
  });
}

function addStatementCard(slide: SlideLike, x: number, y: number, w: number, body: string, accent: string) {
  slide.addShape("rect", {
    x,
    y,
    w,
    h: 1.1,
    line: { color: accent, pt: 1.2 },
    fill: { color: C.panel2, transparency: 4 },
  });
  slide.addShape("ellipse", {
    x: x + 0.22,
    y: y + 0.22,
    w: 0.62,
    h: 0.62,
    line: { color: accent, transparency: 78, pt: 1 },
    fill: { color: accent, transparency: 78 },
  });
  slide.addText(body, {
    x: x + 1.04,
    y: y + 0.26,
    w: w - 1.22,
    h: 0.6,
    fontFace: "Aptos",
    fontSize: 12,
    color: C.text,
    margin: 0,
    breakLine: false,
  });
}

function addDiagramPanel(
  slide: SlideLike,
  opts: { x: number; y: number; w: number; h: number; image: string; tag?: string; caption?: string },
) {
  const { x, y, w, h, image, tag, caption } = opts;
  slide.addShape("rect", {
    x,
    y,
    w,
    h,
    line: { color: C.line, pt: 1 },
    fill: { color: "F8FBFF" },
  });
  if (tag) {
    slide.addShape("rect", {
      x: x + 0.16,
      y: y + 0.14,
      w: Math.max(1.1, tag.length * 0.09),
      h: 0.22,
      line: { color: C.orange, pt: 0.8 },
      fill: { color: "FFF8EC", transparency: 8 },
    });
    slide.addText(tag, {
      x: x + 0.2,
      y: y + 0.155,
      w: Math.max(1.0, tag.length * 0.085),
      h: 0.13,
      fontFace: "Aptos",
      fontSize: 7.8,
      bold: true,
      color: C.orange,
      margin: 0,
    });
  }
  slide.addImage({
    path: image,
    x: x + 0.1,
    y: y + 0.1,
    w: w - 0.2,
    h: h - (caption ? 0.38 : 0.2),
    sizing: {
      type: "contain",
      x: x + 0.1,
      y: y + 0.1,
      w: w - 0.2,
      h: h - (caption ? 0.38 : 0.2),
    },
  });
  if (caption) {
    slide.addText(caption, {
      x: x + 0.15,
      y: y + h - 0.24,
      w: w - 0.3,
      h: 0.14,
      fontFace: "Aptos",
      fontSize: 8.2,
      italic: true,
      color: "5A6D94",
      align: "center",
      margin: 0,
    });
  }
}

function addMiniNote(slide: SlideLike, x: number, y: number, w: number, title: string, body: string, accent: string) {
  slide.addShape("rect", {
    x,
    y,
    w,
    h: 0.92,
    line: { color: accent, pt: 1.1 },
    fill: { color: C.panel2, transparency: 6 },
  });
  slide.addText(title, {
    x: x + 0.16,
    y: y + 0.12,
    w: w - 0.24,
    h: 0.16,
    fontFace: "Aptos",
    fontSize: 9.2,
    bold: true,
    color: accent,
    margin: 0,
  });
  slide.addText(body, {
    x: x + 0.16,
    y: y + 0.34,
    w: w - 0.24,
    h: 0.42,
    fontFace: "Aptos",
    fontSize: 9.9,
    color: C.text,
    margin: 0,
  });
}

function addTOCSlide(slide: SlideLike) {
  addThemeBackground(slide);
  addTitle(slide, "TABLE OF CONTENTS");

  const left = [
    "Introduction and presentation objective",
    "High-level system architecture",
    "Detailed system wiring",
    "Realtime scoring flow",
  ];
  const right = [
    "Low-level process orchestration",
    "AWS services and runtime roles",
    "Final aggregation and Judge05 output",
    "Closing remarks",
  ];

  slide.addText(left.map((item, idx) => ({ text: `${idx + 1}. ${item}`, options: { bullet: { indent: 12 } } })), {
    x: 0.9,
    y: 2.0,
    w: 5.2,
    h: 3.8,
    fontFace: "Aptos",
    fontSize: 16,
    color: C.white,
    margin: 0,
    breakLine: false,
  });
  slide.addText(right.map((item, idx) => ({ text: `${idx + 5}. ${item}`, options: { bullet: { indent: 12 } } })), {
    x: 6.9,
    y: 2.0,
    w: 5.4,
    h: 3.8,
    fontFace: "Aptos",
    fontSize: 16,
    color: C.white,
    margin: 0,
    breakLine: false,
  });

  slide.addShape("rect", {
    x: 0.82,
    y: 1.86,
    w: 5.4,
    h: 4.1,
    line: { color: C.blue, transparency: 70, pt: 1 },
    fill: { color: C.panel, transparency: 82 },
  });
  slide.addShape("rect", {
    x: 6.82,
    y: 1.86,
    w: 5.55,
    h: 4.1,
    line: { color: C.purple, transparency: 72, pt: 1 },
    fill: { color: C.panel, transparency: 84 },
  });
}

function addObjectiveSlide(slide: SlideLike) {
  addThemeBackground(slide);
  addTitle(slide, "Presentation Objective");

  addInfoCard(slide, {
    x: 0.7,
    y: 1.7,
    w: 5.8,
    h: 1.75,
    title: "Explain the live scoring pipeline",
    body: "Show how Firebase, Jetson capture nodes, AWS inference, and async minor scoring work together during a live Poomsae performance.",
    accent: C.blue,
  });
  addInfoCard(slide, {
    x: 7.0,
    y: 1.7,
    w: 5.6,
    h: 1.75,
    title: "Separate major and minor paths",
    body: "Highlight the design choice that keeps major-error detection on the hot path while minor deductions are computed asynchronously.",
    accent: C.purple,
  });
  addInfoCard(slide, {
    x: 0.7,
    y: 3.78,
    w: 5.8,
    h: 1.75,
    title: "Clarify data ownership",
    body: "Identify which services manage room state, stream ingestion, step images, queueing, scoring logic, and final score publication.",
    accent: C.cyan,
  });
  addInfoCard(slide, {
    x: 7.0,
    y: 3.78,
    w: 5.6,
    h: 1.75,
    title: "Present Judge05 publication flow",
    body: "Show how finalJudgeScores and Judge05 are derived from human judge input, major events, and cloudStepResults.",
    accent: C.orange,
  });
}

function addHighLevelSlide(slide: SlideLike) {
  addThemeBackground(slide);
  addTitle(slide, "System Architecture Overview", "A single view of the control plane, edge capture, and cloud scoring path");

  addDiagramPanel(slide, {
    x: 0.72,
    y: 1.75,
    w: 8.55,
    h: 5.0,
    image: ASSETS.highLevel,
    tag: "HIGH-LEVEL",
    caption: "Firebase coordinates state, Jetsons stream frames, and AWS splits realtime and async scoring responsibilities.",
  });

  addInfoCard(slide, {
    x: 9.55,
    y: 1.86,
    w: 3.0,
    h: 1.45,
    title: "Firebase backbone",
    body: "Manages room state, judge inputs, device bindings, cloudStepResults, and final score publication.",
    accent: C.orange,
  });
  addInfoCard(slide, {
    x: 9.55,
    y: 3.5,
    w: 3.0,
    h: 1.45,
    title: "Realtime path",
    body: "Jetson -> ALB -> Realtime API detects steps and major errors without waiting for minor checks.",
    accent: C.blue,
  });
  addInfoCard(slide, {
    x: 9.55,
    y: 5.14,
    w: 3.0,
    h: 1.45,
    title: "Final output",
    body: "The aggregator merges major and minor results and writes Judge05 plus finalJudgeScores back to Firebase.",
    accent: C.cyan,
  });
}

function addDetailedWiringSlide(slide: SlideLike) {
  addThemeBackground(slide);
  addTitle(slide, "Detailed System Wiring", "A more explicit map of Firebase, Jetson capture, compute, storage, and observability");

  addDiagramPanel(slide, {
    x: 0.7,
    y: 1.72,
    w: 11.95,
    h: 4.85,
    image: ASSETS.lowLevelArch,
    tag: "RUNTIME TOPOLOGY",
    caption: "Detailed dependency map across room coordination, frame ingestion, async minor scoring, and final aggregation.",
  });

  addMiniNote(slide, 0.86, 6.72, 3.8, "Control + state", "Firebase Realtime Database is the shared coordination layer across operator, judges, devices, and AI services.", C.orange);
  addMiniNote(slide, 4.78, 6.72, 4.0, "Async reliability", "S3, DynamoDB, SQS, and Lambda decouple minor-rule evaluation from live inference.", C.blue);
  addMiniNote(slide, 8.92, 6.72, 3.56, "Observability", "CloudWatch and explicit service boundaries make the pipeline easier to debug and demonstrate.", C.teal);
}

function addFlowStep(slide: SlideLike, x: number, y: number, w: number, num: number, title: string, accent: string) {
  slide.addShape("rect", {
    x,
    y,
    w,
    h: 1.18,
    line: { color: accent, pt: 1.2 },
    fill: { color: C.panel2, transparency: 4 },
  });
  slide.addShape("ellipse", {
    x: x + 0.15,
    y: y + 0.18,
    w: 0.28,
    h: 0.28,
    line: { color: accent, transparency: 100 },
    fill: { color: accent },
  });
  slide.addText(String(num), {
    x: x + 0.22,
    y: y + 0.205,
    w: 0.12,
    h: 0.1,
    fontFace: "Aptos",
    fontSize: 8.5,
    bold: true,
    color: C.bgDeep,
    align: "center",
    margin: 0,
  });
  slide.addText(title, {
    x: x + 0.52,
    y: y + 0.22,
    w: w - 0.68,
    h: 0.56,
    fontFace: "Aptos",
    fontSize: 10.5,
    bold: true,
    color: C.white,
    margin: 0,
    breakLine: false,
  });
}

function addRealtimeFlowSlide(slide: SlideLike) {
  addThemeBackground(slide);
  addTitle(slide, "Realtime Flow", "A cleaner explanation of what happens from room start to final AI-assisted score");

  const steps = [
    ["Web portal creates room", C.orange],
    ["Firebase pushes room binding", C.orange],
    ["Jetson devices stream frames", C.teal],
    ["Realtime API detects steps + major errors", C.blue],
    ["S3 stores step images", C.purple],
    ["Minor worker returns cloudStepResults", C.orange],
    ["Aggregator publishes Judge05", C.blue],
  ] as const;

  const topY = 2.05;
  const bottomY = 4.2;
  const w = 1.7;
  const gap = 0.18;
  const x0 = 0.62;

  for (let i = 0; i < 4; i++) {
    addFlowStep(slide, x0 + i * (w + gap), topY, w, i + 1, steps[i][0], steps[i][1]);
  }
  for (let i = 0; i < 3; i++) {
    addFlowStep(slide, 2.2 + i * 3.45, bottomY, 2.55, i + 5, steps[i + 4][0], steps[i + 4][1]);
  }

  for (let i = 0; i < 3; i++) {
    slide.addShape("chevron", {
      x: x0 + i * (w + gap) + w + 0.03,
      y: topY + 0.34,
      w: 0.24,
      h: 0.42,
      line: { color: C.line, transparency: 100 },
      fill: { color: C.line },
    });
  }
  slide.addShape("line", {
    x: 6.75,
    y: 3.24,
    w: 0,
    h: 0.74,
    line: { color: C.line, pt: 1.6, endArrowType: "triangle" },
  });
  slide.addShape("chevron", {
    x: 4.88,
    y: bottomY + 0.34,
    w: 0.24,
    h: 0.42,
    line: { color: C.line, transparency: 100 },
    fill: { color: C.line },
  });
  slide.addShape("chevron", {
    x: 8.33,
    y: bottomY + 0.34,
    w: 0.24,
    h: 0.42,
    line: { color: C.line, transparency: 100 },
    fill: { color: C.line },
  });

  addStatementCard(slide, 0.8, 6.15, 5.6, "Major-error events are written quickly so the live system remains responsive during performance.", C.red);
  addStatementCard(slide, 6.78, 6.15, 5.75, "Minor deductions are queued after step images arrive, then merged before the final Judge05 output is published.", C.cyan);
}

function addLowLevelProcessSlide(slide: SlideLike) {
  addThemeBackground(slide);
  addTitle(slide, "Low-Level Process Diagram", "The end-to-end event chain that connects realtime inference, async deductions, and final scoring");

  addDiagramPanel(slide, {
    x: 0.68,
    y: 1.72,
    w: 12.0,
    h: 5.65,
    image: ASSETS.lowLevelProcess,
    tag: "LOW-LEVEL FLOW",
    caption: "Detailed process view with separate lanes for realtime path, async minor branch, and final scoring.",
  });
}

function addAwsSlide(slide: SlideLike) {
  addThemeBackground(slide);
  addTitle(slide, "AWS Services Diagram", "Cloud components that power frame ingestion, storage, async minor evaluation, and final aggregation");

  addDiagramPanel(slide, {
    x: 0.68,
    y: 1.72,
    w: 8.9,
    h: 5.15,
    image: ASSETS.aws,
    tag: "AWS RUNTIME",
    caption: "Ingress, async processing, observability, and aggregation services in the AWS layer.",
  });

  addInfoCard(slide, {
    x: 9.84,
    y: 1.9,
    w: 2.55,
    h: 1.45,
    title: "Ingress + inference",
    body: "ALB receives /v1/frame traffic and ECS Realtime API runs the main scoring model.",
    accent: C.blue,
  });
  addInfoCard(slide, {
    x: 9.84,
    y: 3.55,
    w: 2.55,
    h: 1.45,
    title: "Async minor branch",
    body: "S3 images, DynamoDB manifesting, SQS, and Lambda evaluate minor deductions after capture.",
    accent: C.purple,
  });
  addInfoCard(slide, {
    x: 9.84,
    y: 5.2,
    w: 2.55,
    h: 1.45,
    title: "Ops support",
    body: "ECR, Secrets Manager, and CloudWatch support deployment, credentials, and runtime visibility.",
    accent: C.orange,
  });
}

function addScoringSlide(slide: SlideLike) {
  addThemeBackground(slide);
  addTitle(slide, "Final Aggregation and Score Publication", "Where major events, minor deductions, and judge inputs become the official AI-assisted score");

  addDiagramPanel(slide, {
    x: 0.68,
    y: 1.78,
    w: 7.4,
    h: 4.95,
    image: ASSETS.aggregator,
    tag: "FINAL AGGREGATOR",
    caption: "Aggregator inputs, formula, and Firebase output paths.",
  });

  addInfoCard(slide, {
    x: 8.45,
    y: 1.92,
    w: 4.18,
    h: 1.42,
    title: "Score logic",
    body: "Final AI score = base performance score - major deductions - minor deductions.",
    accent: C.orange,
  });
  addInfoCard(slide, {
    x: 8.45,
    y: 3.6,
    w: 4.18,
    h: 1.42,
    title: "Published outputs",
    body: "Aggregator writes both finalJudgeScores for display and Judge05 for official evaluation paths.",
    accent: C.blue,
  });
  addInfoCard(slide, {
    x: 8.45,
    y: 5.28,
    w: 4.18,
    h: 1.42,
    title: "Reviewability",
    body: "Because the inputs are explicit, the score path is easier to validate during demos and referee discussions.",
    accent: C.cyan,
  });
}

async function buildDeck() {
  ensureAssets();

  const pptx = new PptxGenJS();
  pptx.layout = "LAYOUT_WIDE";
  pptx.author = "OpenAI Codex";
  pptx.company = "Harishan Project";
  pptx.subject = "Taekwondo Poomsae Live Scoring";
  pptx.title = "Taekwondo Poomsae Architecture Slides";
  pptx.lang = "en-US";
  pptx.theme = {
    headFontFace: "Aptos Display",
    bodyFontFace: "Aptos",
    lang: "en-US",
  };

  let slide = pptx.addSlide();
  addFullBleedImage(slide, ASSETS.cover);

  slide = pptx.addSlide();
  addTOCSlide(slide);
  addFooter(slide, 2);

  slide = pptx.addSlide();
  addObjectiveSlide(slide);
  addFooter(slide, 3);

  slide = pptx.addSlide();
  addHighLevelSlide(slide);
  addFooter(slide, 4);

  slide = pptx.addSlide();
  addDetailedWiringSlide(slide);
  addFooter(slide, 5);

  slide = pptx.addSlide();
  addRealtimeFlowSlide(slide);
  addFooter(slide, 6);

  slide = pptx.addSlide();
  addLowLevelProcessSlide(slide);
  addFooter(slide, 7);

  slide = pptx.addSlide();
  addAwsSlide(slide);
  addFooter(slide, 8);

  slide = pptx.addSlide();
  addScoringSlide(slide);
  addFooter(slide, 9);

  slide = pptx.addSlide();
  addFullBleedImage(slide, ASSETS.thankYou);

  await pptx.writeFile({ fileName: OUT_FILE });
  console.log(OUT_FILE);
}

buildDeck().catch((err) => {
  console.error(err);
  process.exit(1);
});
