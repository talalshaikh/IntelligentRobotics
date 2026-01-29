"""Pydantic schemas for certificate generation API."""
from __future__ import annotations

from typing import List, Literal

from pydantic import BaseModel, Field, validator


AwardType = Literal["1st", "2nd", "3rd", "bcs_prize", "participation"]


class CertificateRequest(BaseModel):
    team_name: str = Field(..., min_length=1, strip_whitespace=True)
    members: List[str] = Field(..., min_items=1, max_items=3)
    award_type: AwardType

    @validator("members", each_item=True)
    def validate_member(cls, value: str) -> str:
        trimmed = value.strip()
        if not trimmed:
            raise ValueError("member names cannot be empty")
        return trimmed

    @validator("team_name")
    def validate_team_name(cls, value: str) -> str:
        if not value.strip():
            raise ValueError("team name cannot be empty")
        return value.strip()
