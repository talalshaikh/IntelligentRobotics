"""Certificate layout constants shared across generators."""
from __future__ import annotations

from dataclasses import dataclass
from typing import Dict

from reportlab.lib import colors

MM_TO_PT = 2.83464567
PAGE_WIDTH_MM = 297
PAGE_HEIGHT_MM = 210
PAGE_WIDTH = PAGE_WIDTH_MM * MM_TO_PT
PAGE_HEIGHT = PAGE_HEIGHT_MM * MM_TO_PT
MARGIN_MM = 15
MARGIN = MARGIN_MM * MM_TO_PT

COLOR_BURGUNDY = colors.HexColor("#980031")
COLOR_BLUE = colors.HexColor("#0067B3")
COLOR_TEXT = colors.HexColor("#333333")

TITLE_BY_AWARD: Dict[str, str] = {
    "participation": "CERTIFICATE OF PARTICIPATION",
    "1st": "CERTIFICATE OF ACHIEVEMENT",
    "2nd": "CERTIFICATE OF ACHIEVEMENT",
    "3rd": "CERTIFICATE OF ACHIEVEMENT",
    "bcs_prize": "CERTIFICATE OF ACHIEVEMENT",
}

AWARD_DESCRIPTIONS: Dict[str, str] = {
    "participation": "for outstanding participation",
    "1st": "for securing First Place",
    "2nd": "for securing Second Place",
    "3rd": "for securing Third Place",
    "bcs_prize": "for earning the BCS Special Prize",
}

COMPETITION_NAME = "Heriot-Watt Programming Competition 2026"
EVENT_DATE = "31/01/2026"
SIGNATORY_LINE = "On behalf of Heriot-Watt University"


@dataclass(frozen=True)
class LogoPlaceholder:
    label: str
    width_mm: float
    height_mm: float

    @property
    def width(self) -> float:
        return self.width_mm * MM_TO_PT

    @property
    def height(self) -> float:
        return self.height_mm * MM_TO_PT


HWU_LOGO = LogoPlaceholder("HWU", width_mm=40, height_mm=25)
BCS_LOGO = LogoPlaceholder("BCS", width_mm=35, height_mm=25)

TITLE_FONT = "Times-Bold"
BODY_FONT = "Times-Roman"

BORDER_STROKE_WIDTH = 3
INNER_BORDER_OFFSET_MM = 8
INNER_BORDER_OFFSET = INNER_BORDER_OFFSET_MM * MM_TO_PT
