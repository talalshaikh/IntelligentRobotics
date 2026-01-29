import { PDFDocument, rgb, StandardFonts, PDFPage, PDFImage } from 'pdf-lib';
import { AwardType } from '../types';

// Colors
const DARK_GREEN = rgb(0 / 255, 103 / 255, 71 / 255); // #006747
const TEXT_COLOR = rgb(26 / 255, 26 / 255, 26 / 255); // #1a1a1a
const GRAY = rgb(156 / 255, 163 / 255, 175 / 255); // gray-400
const LIGHT_GRAY = rgb(209 / 255, 213 / 255, 219 / 255); // gray-300

// Award colors
const GOLD = rgb(201 / 255, 162 / 255, 39 / 255);
const SILVER = rgb(113 / 255, 112 / 255, 110 / 255);
const BRONZE = rgb(160 / 255, 82 / 255, 45 / 255);
const GREEN = rgb(0 / 255, 103 / 255, 71 / 255);

// A4 Landscape dimensions in points
const PAGE_WIDTH = 841.89;
const PAGE_HEIGHT = 595.28;
const MARGIN = 25;

interface CertificateParams {
  teamName: string;
  members: string[];
  awardType: AwardType;
}

const AWARD_COLORS: Record<AwardType, typeof GOLD> = {
  '1st': GOLD,
  '2nd': SILVER,
  '3rd': BRONZE,
  'bcs_prize': GREEN,
  'participation': GREEN,
};

const AWARD_TEXT: Record<AwardType, { super?: string; main: string }> = {
  '1st': { super: '1ST', main: 'PLACE' },
  '2nd': { super: '2ND', main: 'PLACE' },
  '3rd': { super: '3RD', main: 'PLACE' },
  'bcs_prize': { main: 'BCS SPECIAL PRIZE' },
  'participation': { main: 'PARTICIPATION' },
};

async function fetchImage(url: string): Promise<ArrayBuffer> {
  const response = await fetch(url);
  return await response.arrayBuffer();
}

function drawCircuitPattern(page: PDFPage) {
  const startX = PAGE_WIDTH - 250;
  const opacity = 0.12;

  // Vertical and horizontal lines
  const lines = [
    { start: { x: startX + 30, y: PAGE_HEIGHT - 40 }, end: { x: startX + 30, y: PAGE_HEIGHT - 120 } },
    { start: { x: startX + 30, y: PAGE_HEIGHT - 120 }, end: { x: startX + 90, y: PAGE_HEIGHT - 120 } },
    { start: { x: startX + 90, y: PAGE_HEIGHT - 120 }, end: { x: startX + 90, y: PAGE_HEIGHT - 200 } },
    { start: { x: startX + 150, y: PAGE_HEIGHT - 60 }, end: { x: startX + 150, y: PAGE_HEIGHT - 150 } },
    { start: { x: startX + 150, y: PAGE_HEIGHT - 150 }, end: { x: startX + 100, y: PAGE_HEIGHT - 150 } },
    { start: { x: startX + 20, y: PAGE_HEIGHT - 300 }, end: { x: startX + 80, y: PAGE_HEIGHT - 300 } },
    { start: { x: startX + 80, y: PAGE_HEIGHT - 300 }, end: { x: startX + 80, y: PAGE_HEIGHT - 380 } },
    { start: { x: startX + 80, y: PAGE_HEIGHT - 380 }, end: { x: startX + 140, y: PAGE_HEIGHT - 380 } },
    { start: { x: startX + 180, y: PAGE_HEIGHT - 250 }, end: { x: startX + 180, y: PAGE_HEIGHT - 350 } },
    { start: { x: startX + 180, y: PAGE_HEIGHT - 350 }, end: { x: startX + 130, y: PAGE_HEIGHT - 350 } },
    { start: { x: startX + 130, y: PAGE_HEIGHT - 350 }, end: { x: startX + 130, y: PAGE_HEIGHT - 450 } },
    { start: { x: startX + 60, y: PAGE_HEIGHT - 450 }, end: { x: startX + 60, y: PAGE_HEIGHT - 520 } },
    { start: { x: startX + 60, y: PAGE_HEIGHT - 520 }, end: { x: startX + 120, y: PAGE_HEIGHT - 520 } },
  ];

  lines.forEach(line => {
    page.drawLine({
      start: line.start,
      end: line.end,
      thickness: 1.2,
      color: DARK_GREEN,
      opacity,
    });
  });

  // Circuit nodes
  const nodes = [
    { x: startX + 30, y: PAGE_HEIGHT - 120 },
    { x: startX + 90, y: PAGE_HEIGHT - 200 },
    { x: startX + 150, y: PAGE_HEIGHT - 60 },
    { x: startX + 100, y: PAGE_HEIGHT - 150 },
    { x: startX + 140, y: PAGE_HEIGHT - 380 },
    { x: startX + 80, y: PAGE_HEIGHT - 300 },
    { x: startX + 130, y: PAGE_HEIGHT - 450 },
    { x: startX + 120, y: PAGE_HEIGHT - 520 },
    { x: startX + 180, y: PAGE_HEIGHT - 250 },
  ];

  nodes.forEach(node => {
    page.drawCircle({
      x: node.x,
      y: node.y,
      size: 4,
      color: DARK_GREEN,
      opacity,
    });
  });
}

function drawMedal(page: PDFPage, x: number, y: number, color: typeof GOLD, isBcsRibbon: boolean) {
  if (isBcsRibbon) {
    // Green ribbon/rosette for BCS
    page.drawEllipse({
      x,
      y: y + 12,
      xScale: 18,
      yScale: 20,
      color,
    });
    // Ribbon tails
    page.drawRectangle({
      x: x - 8,
      y: y - 35,
      width: 6,
      height: 40,
      color,
    });
    page.drawRectangle({
      x: x + 2,
      y: y - 35,
      width: 6,
      height: 40,
      color,
    });
    // Highlight
    page.drawEllipse({
      x: x - 5,
      y: y + 16,
      xScale: 5,
      yScale: 6,
      color: rgb(1, 1, 1),
      opacity: 0.25,
    });
  } else {
    // Medal for places
    // Ribbon
    page.drawRectangle({
      x: x - 8,
      y: y + 10,
      width: 16,
      height: 28,
      color,
      opacity: 0.85,
    });
    // Medal circle
    page.drawCircle({
      x,
      y: y - 12,
      size: 22,
      color,
    });
    // Inner decorative circles
    page.drawCircle({
      x,
      y: y - 12,
      size: 17,
      borderColor: rgb(1, 1, 1),
      borderWidth: 1.5,
      opacity: 0.35,
    });
    page.drawCircle({
      x,
      y: y - 12,
      size: 11,
      borderColor: rgb(1, 1, 1),
      borderWidth: 1,
      opacity: 0.2,
    });
    // Highlight
    page.drawEllipse({
      x: x - 6,
      y: y - 6,
      xScale: 5,
      yScale: 7,
      color: rgb(1, 1, 1),
      opacity: 0.25,
    });
  }
}

export async function generateCertificatePDF(params: CertificateParams): Promise<Uint8Array> {
  const { teamName, members, awardType } = params;

  const pdfDoc = await PDFDocument.create();
  const page = pdfDoc.addPage([PAGE_WIDTH, PAGE_HEIGHT]);

  // Embed fonts
  const helvetica = await pdfDoc.embedFont(StandardFonts.Helvetica);
  const helveticaBold = await pdfDoc.embedFont(StandardFonts.HelveticaBold);
  const helveticaBoldOblique = await pdfDoc.embedFont(StandardFonts.HelveticaBoldOblique);

  // Load and embed logos
  let hwuLogo: PDFImage | null = null;
  let bcsLogo: PDFImage | null = null;

  try {
    const hwuImageBytes = await fetchImage('/logos/hwu-logo.png');
    hwuLogo = await pdfDoc.embedPng(hwuImageBytes);
  } catch (e) {
    console.warn('Could not load HWU logo:', e);
  }

  try {
    const bcsImageBytes = await fetchImage('/logos/bcs-logo.png');
    bcsLogo = await pdfDoc.embedPng(bcsImageBytes);
  } catch (e) {
    console.warn('Could not load BCS logo:', e);
  }

  // Draw circuit pattern
  drawCircuitPattern(page);

  // Draw border
  page.drawRectangle({
    x: MARGIN,
    y: MARGIN,
    width: PAGE_WIDTH - 2 * MARGIN,
    height: PAGE_HEIGHT - 2 * MARGIN,
    borderColor: LIGHT_GRAY,
    borderWidth: 1,
  });

  // Draw HWU Logo (top left)
  let yPos = PAGE_HEIGHT - MARGIN - 15;
  if (hwuLogo) {
    const hwuDims = hwuLogo.scale(0.18);
    page.drawImage(hwuLogo, {
      x: MARGIN + 15,
      y: yPos - hwuDims.height,
      width: hwuDims.width,
      height: hwuDims.height,
    });
  } else {
    // Fallback text
    page.drawText('HERIOT-WATT', {
      x: MARGIN + 20,
      y: yPos - 15,
      size: 14,
      font: helveticaBold,
      color: DARK_GREEN,
    });
    page.drawText('UNIVERSITY', {
      x: MARGIN + 20,
      y: yPos - 30,
      size: 10,
      font: helvetica,
      color: DARK_GREEN,
    });
  }

  // Draw BCS Logo (top right)
  if (bcsLogo) {
    const bcsDims = bcsLogo.scale(0.12);
    page.drawImage(bcsLogo, {
      x: PAGE_WIDTH - MARGIN - bcsDims.width - 15,
      y: yPos - bcsDims.height,
      width: bcsDims.width,
      height: bcsDims.height,
    });
  } else {
    // Fallback text
    const bcsText = 'bcs';
    const bcsWidth = helveticaBoldOblique.widthOfTextAtSize(bcsText, 24);
    page.drawText(bcsText, {
      x: PAGE_WIDTH - MARGIN - bcsWidth - 20,
      y: yPos - 20,
      size: 24,
      font: helveticaBoldOblique,
      color: DARK_GREEN,
    });
  }

  // Competition title
  yPos = PAGE_HEIGHT - 110;
  const compTitle = 'Heriot-Watt Programming Competition 2026';
  const compTitleWidth = helvetica.widthOfTextAtSize(compTitle, 14);
  page.drawText(compTitle, {
    x: (PAGE_WIDTH - compTitleWidth) / 2,
    y: yPos,
    size: 14,
    font: helvetica,
    color: DARK_GREEN,
  });

  // Certificate of Achievement
  yPos -= 30;
  const certTitle = 'CERTIFICATE OF ACHIEVEMENT';
  const certTitleWidth = helveticaBold.widthOfTextAtSize(certTitle, 26);
  page.drawText(certTitle, {
    x: (PAGE_WIDTH - certTitleWidth) / 2,
    y: yPos,
    size: 26,
    font: helveticaBold,
    color: TEXT_COLOR,
  });

  // Award text with medal
  yPos -= 55;
  const awardColor = AWARD_COLORS[awardType];
  const awardText = AWARD_TEXT[awardType];

  let awardFullText = awardText.super ? `${awardText.super} ${awardText.main}` : awardText.main;
  const awardFontSize = awardText.super ? 44 : 38;
  const awardWidth = helveticaBoldOblique.widthOfTextAtSize(awardFullText, awardFontSize);
  const medalSpace = 55;
  const awardX = (PAGE_WIDTH - awardWidth - medalSpace) / 2;

  page.drawText(awardFullText, {
    x: awardX,
    y: yPos,
    size: awardFontSize,
    font: helveticaBoldOblique,
    color: awardColor,
  });

  // Draw medal/ribbon
  drawMedal(page, awardX + awardWidth + 40, yPos + 12, awardColor, awardType === 'bcs_prize');

  // Presented to Team
  yPos -= 65;
  const labelX = MARGIN + 50;

  page.drawText('Presented to Team:', {
    x: labelX,
    y: yPos,
    size: 13,
    font: helvetica,
    color: TEXT_COLOR,
  });

  const teamLabelWidth = helvetica.widthOfTextAtSize('Presented to Team:', 13);
  const teamNameX = labelX + teamLabelWidth + 12;
  const lineEndX = PAGE_WIDTH - MARGIN - 100;

  page.drawText(teamName, {
    x: teamNameX,
    y: yPos,
    size: 13,
    font: helveticaBold,
    color: TEXT_COLOR,
  });
  page.drawLine({
    start: { x: teamNameX - 2, y: yPos - 4 },
    end: { x: lineEndX, y: yPos - 4 },
    thickness: 0.75,
    color: GRAY,
  });

  // Team Members
  yPos -= 35;
  page.drawText('Team Members:', {
    x: labelX,
    y: yPos,
    size: 13,
    font: helvetica,
    color: TEXT_COLOR,
  });

  const memberStartX = labelX + 30;
  const filteredMembers = members.filter(m => m.trim());

  for (let i = 0; i < 3; i++) {
    yPos -= 26;
    const memberName = filteredMembers[i] || '';

    if (memberName) {
      page.drawText(memberName, {
        x: memberStartX,
        y: yPos,
        size: 12,
        font: helvetica,
        color: TEXT_COLOR,
      });
    }

    page.drawLine({
      start: { x: memberStartX - 2, y: yPos - 4 },
      end: { x: lineEndX, y: yPos - 4 },
      thickness: 0.75,
      color: GRAY,
    });
  }

  // Signature line
  const sigY = MARGIN + 45;
  const sigLineWidth = 280;
  const sigLineX = (PAGE_WIDTH - sigLineWidth) / 2;

  page.drawLine({
    start: { x: sigLineX, y: sigY },
    end: { x: sigLineX + sigLineWidth, y: sigY },
    thickness: 0.75,
    color: GRAY,
  });

  const sigText = 'Signed on behalf of Heriot-Watt University';
  const sigTextWidth = helvetica.widthOfTextAtSize(sigText, 10);
  page.drawText(sigText, {
    x: (PAGE_WIDTH - sigTextWidth) / 2,
    y: sigY - 14,
    size: 10,
    font: helvetica,
    color: GRAY,
  });

  return await pdfDoc.save();
}

export function downloadPDF(pdfBytes: Uint8Array, filename: string): void {
  const blob = new Blob([pdfBytes as BlobPart], { type: 'application/pdf' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  URL.revokeObjectURL(url);
}
