import { PDFDocument, rgb, StandardFonts } from 'pdf-lib';
import { AwardType } from '../types';

// Colors
const BURGUNDY = rgb(152 / 255, 0 / 255, 49 / 255); // #980031
const BLUE = rgb(0 / 255, 103 / 255, 179 / 255); // #0067B3
const TEXT_COLOR = rgb(51 / 255, 51 / 255, 51 / 255); // #333333

// A4 Landscape dimensions in points (1 inch = 72 points)
const PAGE_WIDTH = 841.89; // 297mm
const PAGE_HEIGHT = 595.28; // 210mm
const MARGIN = 42.52; // 15mm

interface CertificateParams {
  teamName: string;
  members: string[];
  awardType: AwardType;
}

const AWARD_TITLES: Record<AwardType, string> = {
  '1st': 'CERTIFICATE OF ACHIEVEMENT',
  '2nd': 'CERTIFICATE OF ACHIEVEMENT',
  '3rd': 'CERTIFICATE OF ACHIEVEMENT',
  'bcs_prize': 'CERTIFICATE OF ACHIEVEMENT',
  'participation': 'CERTIFICATE OF PARTICIPATION',
};

const AWARD_DESCRIPTIONS: Record<AwardType, string> = {
  '1st': 'for securing First Place',
  '2nd': 'for securing Second Place',
  '3rd': 'for securing Third Place',
  'bcs_prize': 'for earning the BCS Special Prize',
  'participation': 'for outstanding participation',
};

export async function generateCertificatePDF(params: CertificateParams): Promise<Uint8Array> {
  const { teamName, members, awardType } = params;

  const pdfDoc = await PDFDocument.create();
  const page = pdfDoc.addPage([PAGE_WIDTH, PAGE_HEIGHT]);

  // Embed fonts
  const timesRoman = await pdfDoc.embedFont(StandardFonts.TimesRoman);
  const timesBold = await pdfDoc.embedFont(StandardFonts.TimesRomanBold);
  const timesItalic = await pdfDoc.embedFont(StandardFonts.TimesRomanItalic);

  // Draw outer border (burgundy)
  page.drawRectangle({
    x: MARGIN,
    y: MARGIN,
    width: PAGE_WIDTH - 2 * MARGIN,
    height: PAGE_HEIGHT - 2 * MARGIN,
    borderColor: BURGUNDY,
    borderWidth: 3,
  });

  // Draw inner border (blue)
  const innerOffset = 22.68; // 8mm
  page.drawRectangle({
    x: MARGIN + innerOffset,
    y: MARGIN + innerOffset,
    width: PAGE_WIDTH - 2 * (MARGIN + innerOffset),
    height: PAGE_HEIGHT - 2 * (MARGIN + innerOffset),
    borderColor: BLUE,
    borderWidth: 2,
  });

  // Logo placeholders
  const logoY = PAGE_HEIGHT - MARGIN - 80;

  // HWU Logo placeholder (left)
  page.drawRectangle({
    x: MARGIN + 30,
    y: logoY,
    width: 113.39, // 40mm
    height: 70.87, // 25mm
    borderColor: BURGUNDY,
    borderWidth: 1,
  });
  page.drawText('Heriot-Watt', {
    x: MARGIN + 45,
    y: logoY + 45,
    size: 12,
    font: timesBold,
    color: BURGUNDY,
  });
  page.drawText('University', {
    x: MARGIN + 50,
    y: logoY + 30,
    size: 10,
    font: timesRoman,
    color: TEXT_COLOR,
  });

  // BCS Logo placeholder (right)
  page.drawRectangle({
    x: PAGE_WIDTH - MARGIN - 30 - 99.21,
    y: logoY,
    width: 99.21, // 35mm
    height: 70.87, // 25mm
    borderColor: BLUE,
    borderWidth: 1,
  });
  page.drawText('BCS', {
    x: PAGE_WIDTH - MARGIN - 30 - 65,
    y: logoY + 45,
    size: 14,
    font: timesBold,
    color: BLUE,
  });
  page.drawText('The Chartered', {
    x: PAGE_WIDTH - MARGIN - 30 - 85,
    y: logoY + 30,
    size: 8,
    font: timesRoman,
    color: TEXT_COLOR,
  });
  page.drawText('Institute for IT', {
    x: PAGE_WIDTH - MARGIN - 30 - 82,
    y: logoY + 18,
    size: 8,
    font: timesRoman,
    color: TEXT_COLOR,
  });

  // Title
  const title = AWARD_TITLES[awardType];
  const titleWidth = timesBold.widthOfTextAtSize(title, 36);
  page.drawText(title, {
    x: (PAGE_WIDTH - titleWidth) / 2,
    y: PAGE_HEIGHT - 180,
    size: 36,
    font: timesBold,
    color: BURGUNDY,
  });

  // "This is to certify that"
  const certifyText = 'This is to certify that';
  const certifyWidth = timesItalic.widthOfTextAtSize(certifyText, 16);
  page.drawText(certifyText, {
    x: (PAGE_WIDTH - certifyWidth) / 2,
    y: PAGE_HEIGHT - 230,
    size: 16,
    font: timesItalic,
    color: TEXT_COLOR,
  });

  // Team name
  const teamWidth = timesBold.widthOfTextAtSize(teamName, 32);
  page.drawText(teamName, {
    x: (PAGE_WIDTH - teamWidth) / 2,
    y: PAGE_HEIGHT - 280,
    size: 32,
    font: timesBold,
    color: TEXT_COLOR,
  });

  // Members
  const membersText = members.filter(m => m.trim()).join(', ');
  const membersWidth = timesRoman.widthOfTextAtSize(membersText, 18);
  page.drawText(membersText, {
    x: (PAGE_WIDTH - membersWidth) / 2,
    y: PAGE_HEIGHT - 320,
    size: 18,
    font: timesRoman,
    color: TEXT_COLOR,
  });

  // Achievement description
  const achievedText = AWARD_DESCRIPTIONS[awardType];
  const achievedWidth = timesItalic.widthOfTextAtSize(achievedText, 16);
  page.drawText(achievedText, {
    x: (PAGE_WIDTH - achievedWidth) / 2,
    y: PAGE_HEIGHT - 360,
    size: 16,
    font: timesItalic,
    color: TEXT_COLOR,
  });

  // "in the"
  const inTheText = 'in the';
  const inTheWidth = timesRoman.widthOfTextAtSize(inTheText, 14);
  page.drawText(inTheText, {
    x: (PAGE_WIDTH - inTheWidth) / 2,
    y: PAGE_HEIGHT - 390,
    size: 14,
    font: timesRoman,
    color: TEXT_COLOR,
  });

  // Competition name
  const compName = 'Heriot-Watt Programming Competition 2026';
  const compWidth = timesBold.widthOfTextAtSize(compName, 22);
  page.drawText(compName, {
    x: (PAGE_WIDTH - compWidth) / 2,
    y: PAGE_HEIGHT - 420,
    size: 22,
    font: timesBold,
    color: BURGUNDY,
  });

  // Date
  const dateText = '31 January 2026';
  const dateWidth = timesRoman.widthOfTextAtSize(dateText, 14);
  page.drawText(dateText, {
    x: (PAGE_WIDTH - dateWidth) / 2,
    y: PAGE_HEIGHT - 450,
    size: 14,
    font: timesRoman,
    color: TEXT_COLOR,
  });

  // Signature line
  const sigLineY = MARGIN + 80;
  page.drawLine({
    start: { x: PAGE_WIDTH / 2 - 120, y: sigLineY },
    end: { x: PAGE_WIDTH / 2 + 120, y: sigLineY },
    thickness: 1.5,
    color: BURGUNDY,
  });

  // Signature label
  const sigText = 'On behalf of Heriot-Watt University';
  const sigWidth = timesRoman.widthOfTextAtSize(sigText, 12);
  page.drawText(sigText, {
    x: (PAGE_WIDTH - sigWidth) / 2,
    y: sigLineY - 20,
    size: 12,
    font: timesRoman,
    color: TEXT_COLOR,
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
