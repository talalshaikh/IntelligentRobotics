"""FastAPI application exposing certificate generation endpoints."""
from __future__ import annotations

import io
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response, StreamingResponse

from .certificate import generator
from .schemas import CertificateRequest

app = FastAPI(title="Certificate Generator API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.post("/api/certificate/generate", response_class=Response)
async def generate_certificate(payload: CertificateRequest) -> Response:
    pdf_bytes = generator.build_certificate(payload.team_name, payload.members, payload.award_type)
    headers = {
        "Content-Disposition": "attachment; filename=certificate.pdf",
        "Content-Type": "application/pdf",
    }
    return Response(content=pdf_bytes, headers=headers, media_type="application/pdf")


@app.post("/api/certificate/preview")
async def preview_certificate(payload: CertificateRequest) -> StreamingResponse:
    png_bytes = generator.build_preview_png(payload.team_name, payload.members, payload.award_type)
    return StreamingResponse(
        io.BytesIO(png_bytes),
        media_type="image/png",
        headers={"Content-Disposition": "inline; filename=certificate-preview.png"},
    )
