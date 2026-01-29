# HWU Programming Competition 2026 - Certificate Generator

A web application to generate PDF certificates for teams competing in the Heriot-Watt Programming Competition 2026.

## Features

- Generate professional PDF certificates
- 5 award types: 1st Place, 2nd Place, 3rd Place, BCS Prize, Participation
- Teams of 1-3 members
- Live preview before download
- Heriot-Watt University + BCS dual branding

## Quick Start

### Backend

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate  # On Windows: .venv\Scripts\activate
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Backend runs at http://localhost:8000

### Frontend

```bash
cd frontend
npm install
npm run dev
```

Frontend runs at http://localhost:5173

## Project Structure

```
certificategenerator/
├── backend/
│   ├── app/
│   │   ├── main.py              # FastAPI endpoints
│   │   ├── schemas.py           # Pydantic models
│   │   └── certificate/
│   │       ├── generator.py     # PDF generation
│   │       └── templates.py     # Layout constants
│   ├── assets/logos/            # Logo images
│   └── requirements.txt
├── frontend/
│   ├── src/
│   │   ├── App.tsx              # Main app
│   │   ├── types.ts             # TypeScript types
│   │   └── components/
│   │       ├── CertificateForm.tsx
│   │       ├── CertificatePreview.tsx
│   │       ├── TextInput.tsx
│   │       └── SelectInput.tsx
│   └── package.json
└── docs/plans/                  # Design documentation
```

## API Endpoints

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/certificate/preview` | POST | Generate PNG preview |
| `/api/certificate/generate` | POST | Generate PDF download |

### Request Body

```json
{
  "team_name": "Team Alpha",
  "members": ["Alice Smith", "Bob Jones"],
  "award_type": "1st"
}
```

Award types: `1st`, `2nd`, `3rd`, `bcs_prize`, `participation`

## Adding Logos

Place logo images in `backend/assets/logos/`:
- `hwu-logo.png` - Heriot-Watt University logo
- `bcs-logo.png` - BCS logo

If logos are missing, placeholders will be shown.

## Tech Stack

- **Frontend**: React 18, TypeScript, Vite, Tailwind CSS
- **Backend**: Python, FastAPI, ReportLab
- **Colors**: HWU Burgundy (#980031), BCS Blue (#0067B3)
