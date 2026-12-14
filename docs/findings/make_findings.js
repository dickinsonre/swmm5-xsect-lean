// Builds "SWMM5 Lean Findings.docx" from findings.js.   node make_findings.js
const fs = require("fs");
const D = require("./findings.js");
const { Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, WidthType, ShadingType,
        HeadingLevel, AlignmentType, BorderStyle, LevelFormat, ExternalHyperlink, Footer, PageNumber } = require("docx");

const FONT = "Arial", MONO = "Courier New";
const W = 9360; // content width, US Letter with 1 in margins
const border = { style: BorderStyle.SINGLE, size: 4, color: "BFBFBF" };
const borders = { top: border, bottom: border, left: border, right: border };

const p = (text, opts = {}) => new Paragraph({ spacing: { after: 120 }, ...opts,
  children: [new TextRun({ text, font: FONT, size: 22, ...(opts.run || {}) })] });
const h = (text, level) => new Paragraph({ heading: level, children: [new TextRun({ text })] });
const bullet = (text) => new Paragraph({ numbering: { reference: "bullets", level: 0 }, spacing: { after: 60 },
  children: [new TextRun({ text, font: FONT, size: 22 })] });
const code = (src) => src.split("\n").map((line, i, a) => new Paragraph({
  spacing: { after: i === a.length - 1 ? 160 : 0 }, shading: { fill: "F2F2F2", type: ShadingType.CLEAR },
  children: [new TextRun({ text: line.length ? line : " ", font: MONO, size: 17 })] }));

function table(head, rows, widths) {
  const cell = (t, w, hdr) => new TableCell({ borders, width: { size: w, type: WidthType.DXA },
    margins: { top: 60, bottom: 60, left: 100, right: 100 },
    shading: hdr ? { fill: "DCE6F0", type: ShadingType.CLEAR } : undefined,
    children: [new Paragraph({ children: [new TextRun({ text: t, font: FONT, size: 19, bold: !!hdr })] })] });
  return new Table({ width: { size: W, type: WidthType.DXA }, columnWidths: widths,
    rows: [new TableRow({ tableHeader: true, children: head.map((t, i) => cell(t, widths[i], true)) }),
           ...rows.map(r => new TableRow({ children: r.map((t, i) => cell(t, widths[i], false)) }))] });
}
const gap = () => new Paragraph({ spacing: { after: 120 }, children: [] });

const body = [];
body.push(new Paragraph({ heading: HeadingLevel.TITLE, children: [new TextRun("SWMM 5.2.4 in Lean: running findings")] }));
body.push(p(`Updated ${D.updated}. ${D.theorems}.`, { run: { italics: true, color: "595959" } }));
body.push(h("Summary", HeadingLevel.HEADING_1));
body.push(p(D.oneParagraph));
body.push(h("What the proofs cover, and what they do not", HeadingLevel.HEADING_1));
for (const t of D.scope) body.push(p(t));
body.push(h("Progress", HeadingLevel.HEADING_1));
body.push(table(["Stage", "Status", "Covers"], D.stages, [3300, 1100, 4960]));
body.push(gap());
body.push(h("Findings at a glance", HeadingLevel.HEADING_1));
body.push(table(["#", "Finding", "Severity", "Where"], D.findings.map(f => [String(f.n), f.title, f.severity, f.where]),
  [500, 4960, 1500, 2400]));
body.push(gap());
body.push(h("Evidence for each finding", HeadingLevel.HEADING_1));
body.push(p("Lean proof: a theorem about the transcribed code. Engine reproduction: the effect seen in the compiled EPA SWMM 5.2.4. Tested patch: a fix built from the same source and run on the same decks."));
body.push(table(["#", "Lean proof", "Engine reproduction", "Tested patch"], D.coverage, [600, 2900, 3460, 2400]));
body.push(gap());
body.push(h("How to reproduce the priority findings", HeadingLevel.HEADING_1));
body.push(p("Engine: EPA SWMM tag v5.2.4 (commit 7952ca8), gcc, -O2 -fopenmp -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=0 (the finding 4 workaround). S is the path to src/solver. Each command builds stock and patched engines, writes its own SI deck and prints the results. Decks, scripts and expected output are listed in docs/REPRODUCE.md and engine/*/results.txt."));
body.push(table(["#", "Command", "Expected: stock / patched / control"], D.reproduce, [800, 4000, 4560]));
body.push(gap());
body.push(h("Findings in detail", HeadingLevel.HEADING_1));
for (const f of D.findings) {
  body.push(h(`${f.n}. ${f.title}`, HeadingLevel.HEADING_2));
  body.push(p(`Severity: ${f.severity}. Status: ${f.status}.`, { run: { italics: true } }));
  for (const t of f.text) body.push(p(t));
  if (f.code) body.push(...code(f.code));
  if (f.table) { body.push(table(f.table.head, f.table.rows, f.table.head.length === 3 ? [4200, 2580, 2580] : [6000, 3360])); body.push(gap()); }
  if (f.table2) { body.push(table(f.table2.head, f.table2.rows, [6000, 3360])); body.push(gap()); }
  if (f.after) body.push(p(f.after));
}
body.push(h("What has been proved", HeadingLevel.HEADING_1));
body.push(table(["Property", "Theorem and engine evidence"], D.proved, [4400, 4960]));
body.push(gap());
body.push(h("What this does not show", HeadingLevel.HEADING_1));
for (const t of D.limits) body.push(bullet(t));
body.push(h("The fixes on small models from the 1729 corpus", HeadingLevel.HEADING_1));
for (const t of D.corpus.intro) body.push(p(t));
body.push(table(D.corpus.head, D.corpus.rows, [2400, 2400, 4560]));
body.push(gap());
body.push(p(D.corpus.after));
body.push(h("Upstream issues", HeadingLevel.HEADING_1));
for (const t of D.issues) body.push(p(t));
body.push(h("USEPA issues, one by one", HeadingLevel.HEADING_1));
for (const t of D.usepa.intro) body.push(p(t));
body.push(table(D.usepa.head, D.usepa.rows, [3000, 1900, 2700, 1760]));
body.push(gap());
body.push(p(D.usepa.after));
body.push(h("Fixed upstream?", HeadingLevel.HEADING_1));
for (const t of D.upstream.intro) body.push(p(t));
body.push(table(D.upstream.head, D.upstream.rows, [2300, 1300, 2200, 2000, 1560]));
body.push(gap());
body.push(p(D.upstream.after));
body.push(h("How many findings are fixed on the EPA GitHub?", HeadingLevel.HEADING_1));
for (const t of D.epafixed.intro) body.push(p(t));
body.push(table(D.epafixed.branchHead, D.epafixed.branchRows, [2200, 1400, 2000, 1500, 2260]));
body.push(p(""));
body.push(table(D.epafixed.head, D.epafixed.rows, [500, 3900, 1300, 1100, 1100, 1460]));
body.push(p(D.epafixed.after));
body.push(h("All fixes together", HeadingLevel.HEADING_1));
for (const t of D.series.intro) body.push(p(t));
body.push(table(D.series.head, D.series.rows, [2400, 2000, 3360, 1600]));
body.push(gap());
body.push(p(D.series.after));
body.push(h("Do the faults carry into OpenSWMM 6?", HeadingLevel.HEADING_1));
for (const t of D.swmm6.intro) body.push(p(t));
body.push(table(D.swmm6.head, D.swmm6.rows, [3060, 1500, 1300, 1700, 1800]));
body.push(gap());
body.push(p(D.swmm6.after));
body.push(h("Where it lives", HeadingLevel.HEADING_1));
for (const [label, url] of D.links) body.push(new Paragraph({ spacing: { after: 120 }, children: [
  new TextRun({ text: `${label}: `, font: FONT, size: 22 }),
  new ExternalHyperlink({ link: url, children: [new TextRun({ text: url, style: "Hyperlink", font: FONT, size: 20 })] })] }));
body.push(h("AI use", HeadingLevel.HEADING_1));
body.push(p(D.ai));

const doc = new Document({
  creator: "Bob Dickinson", title: "SWMM 5.2.4 in Lean: running findings",
  styles: {
    default: { document: { run: { font: FONT, size: 22 } } },
    paragraphStyles: [
      { id: "Title", name: "Title", basedOn: "Normal", next: "Normal", quickFormat: true,
        run: { font: FONT, size: 40, bold: true, color: "1F3864" }, paragraph: { spacing: { before: 0, after: 120 }, keepNext: true } },
      { id: "Heading1", name: "Heading 1", basedOn: "Normal", next: "Normal", quickFormat: true,
        run: { font: FONT, size: 30, bold: true, color: "1F3864" }, paragraph: { spacing: { before: 300, after: 120 }, keepNext: true, outlineLevel: 0 } },
      { id: "Heading2", name: "Heading 2", basedOn: "Normal", next: "Normal", quickFormat: true,
        run: { font: FONT, size: 25, bold: true, color: "2E5395" }, paragraph: { spacing: { before: 240, after: 100 }, keepNext: true, outlineLevel: 1 } },
    ],
  },
  numbering: { config: [{ reference: "bullets", levels: [{ level: 0, format: LevelFormat.BULLET, text: "•",
    alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 720, hanging: 360 } } } }] }] },
  sections: [{
    properties: { page: { size: { width: 12240, height: 15840 }, margin: { top: 1440, right: 1440, bottom: 1440, left: 1440 } } },
    footers: { default: new Footer({ children: [new Paragraph({ alignment: AlignmentType.CENTER, children: [
      new TextRun({ text: "SWMM 5.2.4 in Lean — page ", font: FONT, size: 16, color: "808080" }),
      new TextRun({ children: [PageNumber.CURRENT], font: FONT, size: 16, color: "808080" })] })] }) },
    children: body,
  }],
});
Packer.toBuffer(doc).then(b => { fs.writeFileSync("SWMM5 Lean Findings.docx", b); console.log("wrote SWMM5 Lean Findings.docx"); });
