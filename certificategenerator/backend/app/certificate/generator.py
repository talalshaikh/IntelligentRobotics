"""Certificate PDF and PNG generation helpers."""
from __future__ import annotations

import io
import os
from pathlib import Path
from typing import List, Optional

from reportlab.graphics import renderPM
from reportlab.graphics.shapes import Drawing, Line, Rect, String
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

from . import templates

ASSETS_DIR = Path(__file__).parent.parent.parent / "assets" / "logos"
HWU_LOGO_PATH = ASSETS_DIR / "hwu-logo.png"
BCS_LOGO_PATH = ASSETS_DIR / "bcs-logo.png"


def _get_logo_path(path: Path) -> Optional[Path]:
    """Return logo path if it exists and is a valid image."""
    if path.exists() and path.stat().st_size > 500:  # Filter out placeholder/error files
        return path
    return None


def register_fonts() -> None:
    """Ensure Times fonts exist for consistent styling."""
    for font_name, font_file in ("Times-Roman", "Times.ttf"), ("Times-Bold", "TimesBold.ttf"):
        try:
            pdfmetrics.getFont(font_name)
        except KeyError:
            try:
                pdfmetrics.registerFont(TTFont(font_name, font_file))
            except Exception:
                # If bundled TTFs are missing we still have default core fonts.
                pass


def _draw_border(c: canvas.Canvas) -> None:
    c.setStrokeColor(templates.COLOR_BURGUNDY)
    c.setLineWidth(templates.BORDER_STROKE_WIDTH)
    c.rect(
        templates.MARGIN,
        templates.MARGIN,
        templates.PAGE_WIDTH - 2 * templates.MARGIN,
        templates.PAGE_HEIGHT - 2 * templates.MARGIN,
    )
    c.setStrokeColor(templates.COLOR_BLUE)
    c.rect(
        templates.MARGIN + templates.INNER_BORDER_OFFSET,
        templates.MARGIN + templates.INNER_BORDER_OFFSET,
        templates.PAGE_WIDTH - 2 * (templates.MARGIN + templates.INNER_BORDER_OFFSET),
        templates.PAGE_HEIGHT - 2 * (templates.MARGIN + templates.INNER_BORDER_OFFSET),
    )


def _draw_logos(c: canvas.Canvas) -> None:
    """Draw logos if available, otherwise draw placeholders."""
    label_y = templates.PAGE_HEIGHT - templates.MARGIN - templates.HWU_LOGO.height - 10

    # HWU Logo (left)
    hwu_path = _get_logo_path(HWU_LOGO_PATH)
    if hwu_path:
        c.drawImage(
            str(hwu_path),
            templates.MARGIN + 10,
            label_y,
            width=templates.HWU_LOGO.width,
            height=templates.HWU_LOGO.height,
            preserveAspectRatio=True,
            mask='auto'
        )
    else:
        c.setFont(templates.BODY_FONT, 12)
        c.setStrokeColor(templates.COLOR_BURGUNDY)
        c.rect(templates.MARGIN + 10, label_y, templates.HWU_LOGO.width, templates.HWU_LOGO.height, stroke=1, fill=0)
        c.drawCentredString(templates.MARGIN + 10 + templates.HWU_LOGO.width / 2, label_y + templates.HWU_LOGO.height / 2 - 6, "HWU")

    # BCS Logo (right)
    bcs_path = _get_logo_path(BCS_LOGO_PATH)
    if bcs_path:
        c.drawImage(
            str(bcs_path),
            templates.PAGE_WIDTH - templates.MARGIN - templates.BCS_LOGO.width - 10,
            label_y,
            width=templates.BCS_LOGO.width,
            height=templates.BCS_LOGO.height,
            preserveAspectRatio=True,
            mask='auto'
        )
    else:
        c.setFont(templates.BODY_FONT, 12)
        c.setStrokeColor(templates.COLOR_BLUE)
        c.rect(templates.PAGE_WIDTH - templates.MARGIN - templates.BCS_LOGO.width - 10, label_y, templates.BCS_LOGO.width, templates.BCS_LOGO.height, stroke=1, fill=0)
        c.drawCentredString(templates.PAGE_WIDTH - templates.MARGIN - templates.BCS_LOGO.width / 2 - 10, label_y + templates.BCS_LOGO.height / 2 - 6, "BCS")


def _draw_title(c: canvas.Canvas, award_type: str) -> None:
    title = templates.TITLE_BY_AWARD.get(award_type, "CERTIFICATE")
    c.setFont(templates.TITLE_FONT, 34)
    c.setFillColor(templates.COLOR_BURGUNDY)
    c.drawCentredString(templates.PAGE_WIDTH / 2, templates.PAGE_HEIGHT - 130, title)


def _draw_body(c: canvas.Canvas, team_name: str, members: List[str], award_type: str) -> None:
    c.setFillColor(templates.COLOR_TEXT)
    c.setFont(templates.BODY_FONT, 18)
    text = c.beginText()
    text.setTextOrigin(templates.MARGIN + 40, templates.PAGE_HEIGHT - 190)
    text.setLeading(28)
    text.textLine(f"This certificate is presented to {team_name}")
    text.textLine(f"Team Members: {', '.join(members)}")
    text.textLine(templates.COMPETITION_NAME)
    text.textLine(templates.AWARD_DESCRIPTIONS.get(award_type, "for outstanding efforts"))
    text.textLine(f"Date: {templates.EVENT_DATE}")
    c.drawText(text)


def _draw_footer(c: canvas.Canvas) -> None:
    c.setStrokeColor(templates.COLOR_BURGUNDY)
    c.setLineWidth(1.5)
    line_y = templates.MARGIN + 55
    c.line(templates.PAGE_WIDTH / 2 - 150, line_y, templates.PAGE_WIDTH / 2 + 150, line_y)
    c.setFont(templates.BODY_FONT, 14)
    c.drawCentredString(templates.PAGE_WIDTH / 2, line_y - 18, templates.SIGNATORY_LINE)


def build_certificate(team_name: str, members: List[str], award_type: str) -> bytes:
    register_fonts()
    buffer = io.BytesIO()
    c = canvas.Canvas(buffer, pagesize=landscape(A4))

    _draw_border(c)
    _draw_logos(c)
    _draw_title(c, award_type)
    _draw_body(c, team_name, members, award_type)
    _draw_footer(c)

    c.showPage()
    c.save()
    pdf_value = buffer.getvalue()
    buffer.close()
    return pdf_value


def _drawing_logo_placeholder(x: float, width: float, height: float, label: str):
    from reportlab.graphics.shapes import Group

    group = Group()
    rect = Rect(
        x,
        templates.PAGE_HEIGHT - templates.MARGIN - height - 10,
        width,
        height,
    )
    rect.strokeColor = templates.COLOR_BLUE
    rect.fillColor = None
    group.add(rect)
    text = String(
        x + width / 2,
        templates.PAGE_HEIGHT - templates.MARGIN - height / 2 - 10,
        f"{label} LOGO",
        fontName=templates.BODY_FONT,
        fontSize=12,
        fillColor=templates.COLOR_BURGUNDY,
    )
    text.textAnchor = "middle"
    group.add(text)
    return group


def build_preview_png(team_name: str, members: List[str], award_type: str) -> bytes:
    register_fonts()
    drawing = Drawing(templates.PAGE_WIDTH, templates.PAGE_HEIGHT)

    # Outer border
    outer = Rect(
        templates.MARGIN,
        templates.MARGIN,
        templates.PAGE_WIDTH - 2 * templates.MARGIN,
        templates.PAGE_HEIGHT - 2 * templates.MARGIN,
        strokeWidth=templates.BORDER_STROKE_WIDTH,
        strokeColor=templates.COLOR_BURGUNDY,
    )
    drawing.add(outer)

    inner = Rect(
        templates.MARGIN + templates.INNER_BORDER_OFFSET,
        templates.MARGIN + templates.INNER_BORDER_OFFSET,
        templates.PAGE_WIDTH - 2 * (templates.MARGIN + templates.INNER_BORDER_OFFSET),
        templates.PAGE_HEIGHT - 2 * (templates.MARGIN + templates.INNER_BORDER_OFFSET),
        strokeWidth=2,
        strokeColor=templates.COLOR_BLUE,
    )
    drawing.add(inner)

    # Logos
    drawing.add(
        _drawing_logo_placeholder(
            templates.MARGIN,
            templates.HWU_LOGO.width,
            templates.HWU_LOGO.height,
            templates.HWU_LOGO.label,
        )
    )
    drawing.add(
        _drawing_logo_placeholder(
            templates.PAGE_WIDTH - templates.MARGIN - templates.BCS_LOGO.width,
            templates.BCS_LOGO.width,
            templates.BCS_LOGO.height,
            templates.BCS_LOGO.label,
        )
    )

    # Title
    title = String(
        templates.PAGE_WIDTH / 2,
        templates.PAGE_HEIGHT - 130,
        templates.TITLE_BY_AWARD.get(award_type, "CERTIFICATE"),
        fontName=templates.TITLE_FONT,
        fontSize=34,
        fillColor=templates.COLOR_BURGUNDY,
    )
    title.textAnchor = "middle"
    drawing.add(title)

    # Body
    body_lines = [
        f"This certificate is presented to {team_name}",
        f"Team Members: {', '.join(members)}",
        templates.COMPETITION_NAME,
        templates.AWARD_DESCRIPTIONS.get(award_type, "for outstanding efforts"),
        f"Date: {templates.EVENT_DATE}",
    ]
    start_y = templates.PAGE_HEIGHT - 190
    leading = 28
    for idx, line in enumerate(body_lines):
        text = String(
            templates.MARGIN + 40,
            start_y - idx * leading,
            line,
            fontName=templates.BODY_FONT,
            fontSize=18,
            fillColor=templates.COLOR_TEXT,
        )
        drawing.add(text)

    # Footer
    footer_line = Line(
        templates.PAGE_WIDTH / 2 - 150,
        templates.MARGIN + 55,
        templates.PAGE_WIDTH / 2 + 150,
        templates.MARGIN + 55,
    )
    footer_line.strokeColor = templates.COLOR_BURGUNDY
    footer_line.strokeWidth = 1.5
    drawing.add(footer_line)

    footer_text = String(
        templates.PAGE_WIDTH / 2,
        templates.MARGIN + 37,
        templates.SIGNATORY_LINE,
        fontName=templates.BODY_FONT,
        fontSize=14,
        fillColor=templates.COLOR_TEXT,
    )
    footer_text.textAnchor = "middle"
    drawing.add(footer_text)

    png_bytes = renderPM.drawToString(drawing, fmt="PNG")
    return png_bytes
