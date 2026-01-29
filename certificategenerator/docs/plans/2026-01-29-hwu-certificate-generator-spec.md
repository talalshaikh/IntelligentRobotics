# Heriot-Watt Programming Competition 2026 - Certificate Generator Spec

## Overview

A web application to generate PDF certificates for teams competing in the Heriot-Watt Programming Competition 2026.

**Fixed Event Details:**
- Competition: Heriot-Watt Programming Competition 2026
- Date: 31/01/2026

## Requirements

### Certificate Types (5 total)
| Type | Description |
|------|-------------|
| 1st Place | Winner certificate |
| 2nd Place | Runner-up certificate |
| 3rd Place | Third place certificate |
| BCS Prize | Special BCS award (separate team from rankings) |
| Participation | All other competing teams |

### Team Structure
- Teams of 1-3 students
- Certificate issued per team (lists all member names)
- Team name displayed prominently

### Branding
- Heriot-Watt University logo (left side of header)
- BCS (British Computer Society) logo (right side of header)
- Blank signature line on behalf of Heriot-Watt only

## Certificate Layout

```
┌─────────────────────────────────────────────────────────────┐
│  [HWU Logo]                                    [BCS Logo]   │
│                                                             │
│                    CERTIFICATE OF                           │
│                   [ACHIEVEMENT TYPE]                        │
│                                                             │
│                  This is to certify that                    │
│                                                             │
│                     [TEAM NAME]                             │
│                                                             │
│               [Member 1], [Member 2], [Member 3]            │
│                                                             │
│                achieved [position] in the                   │
│                                                             │
│          Heriot-Watt Programming Competition 2026           │
│                       31/01/2026                            │
│                                                             │
│  ________________________                                   │
│  On behalf of Heriot-Watt University                        │
└─────────────────────────────────────────────────────────────┘
```

## User Interface Flow

### Step 1: Team Entry
Single-page form with:
- Team Name (required)
- Member 1 Name (required)
- Member 2 Name (optional)
- Member 3 Name (optional)
- Award Type dropdown (1st/2nd/3rd/BCS Prize/Participation)

### Step 2: Preview
- Display certificate preview before generating
- Allow edits if needed

### Step 3: Generate & Download
- Generate PDF
- Download individual certificate

### Bulk Entry (optional enhancement)
- "Add Another Team" button to queue multiple teams
- "Generate All" to create ZIP bundle of all certificates

## Tech Stack

| Layer | Technology |
|-------|------------|
| Frontend | React (Next.js or Vite) |
| Backend | Python (FastAPI) |
| PDF Generation | ReportLab or WeasyPrint |
| Styling | Tailwind CSS |

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│                    React Frontend                        │
│  • Team entry form                                       │
│  • Certificate preview                                   │
│  • Download interface                                    │
└───────────────────────┬─────────────────────────────────┘
                        │ HTTP/JSON
                        ▼
┌─────────────────────────────────────────────────────────┐
│                    FastAPI Backend                       │
│  POST /api/certificate/preview                           │
│  POST /api/certificate/generate                          │
└───────────────────────┬─────────────────────────────────┘
                        │
                        ▼
┌─────────────────────────────────────────────────────────┐
│                  PDF Generation                          │
│  • Certificate templates (5 variants)                    │
│  • Logo assets (HWU, BCS)                                │
│  • Font files for consistent rendering                   │
└─────────────────────────────────────────────────────────┘
```

## API Endpoints

### POST /api/certificate/preview
Request:
```json
{
  "team_name": "Team Alpha",
  "members": ["Alice Smith", "Bob Jones"],
  "award_type": "1st"
}
```
Response: PNG image preview

### POST /api/certificate/generate
Request: Same as preview
Response: PDF file download

## File Structure

```
certificategenerator/
├── frontend/
│   ├── src/
│   │   ├── components/
│   │   │   ├── TeamForm.tsx
│   │   │   └── CertificatePreview.tsx
│   │   └── pages/
│   │       └── index.tsx
│   └── package.json
├── backend/
│   ├── app/
│   │   ├── main.py
│   │   ├── certificate/
│   │   │   ├── generator.py
│   │   │   └── templates.py
│   │   └── schemas.py
│   ├── assets/
│   │   ├── logos/
│   │   │   ├── hwu-logo.png
│   │   │   └── bcs-logo.png
│   │   └── fonts/
│   └── requirements.txt
└── README.md
```

## Implementation Plan

### Phase 1: Backend Foundation
1. Set up FastAPI project structure
2. Create certificate data schemas (Pydantic)
3. Implement PDF generation with ReportLab
4. Create 5 certificate template variants
5. Add preview endpoint (returns PNG)
6. Add generate endpoint (returns PDF)

### Phase 2: Frontend
1. Set up React project (Vite recommended for simplicity)
2. Create team entry form component
3. Add certificate preview display
4. Implement download functionality
5. Add "Add Another Team" for bulk entry

### Phase 3: Polish
1. Add form validation
2. Style with Tailwind CSS
3. Test all 5 certificate types
4. Add error handling

## Verification

1. **Unit test**: Generate each certificate type with sample data
2. **Visual test**: Verify logos, fonts, and layout render correctly
3. **End-to-end test**:
   - Enter team with 1 member → preview → download PDF
   - Enter team with 3 members → preview → download PDF
   - Test all 5 award types
4. **PDF validation**: Open generated PDFs in multiple viewers (browser, Adobe, Preview)

## Assets Required

- [ ] Heriot-Watt University logo - fetch from official sources online
- [ ] BCS logo - fetch from official sources online
- [ ] Font files (or use standard web-safe fonts like Georgia, Times New Roman for formal look)
