# Stream Advertising Website Spec

## Project Overview

| Field | Value |
|-------|-------|
| **Project** | Static website rebuild |
| **Client** | Stream Advertising |
| **Domain** | stream-advertising.com |
| **Target Audience** | Potential corporate & retail clients (UAE/Middle East) |
| **Goal** | Showcase services, build credibility, generate leads |

---

## Tech Stack

| Layer | Choice |
|-------|--------|
| **Framework** | Astro |
| **Styling** | Tailwind CSS |
| **Animations** | CSS animations + Intersection Observer (lightweight) |
| **Forms** | Netlify Forms |
| **Hosting** | Netlify |
| **Assets** | Optimized images (WebP), lazy loading |

---

## Design Direction

### Visual Identity Refresh

**Theme:** Premium, modern, creative confidence

**Color Palette (Confirmed):**
- Primary: Deep charcoal (#1a1a1a) - sophistication
- Accent: Electric blue (#0066ff) - energy & creativity
- Neutral: Off-white (#fafafa) - clean canvas
- Gradient accents for depth

**Typography:**
- Headlines: Bold geometric sans-serif (e.g., Clash Display, Satoshi)
- Body: Clean readable sans (e.g., Inter, DM Sans)

**Visual Style:**
- High-contrast imagery
- Generous whitespace
- Subtle micro-animations on scroll
- Grid-based layouts with asymmetric breaks
- Project imagery as hero elements

### Key Design Concepts (from brainstorm)

1. **Project Kaleidoscope Hero** - Dynamic grid/mosaic of project imagery that shifts on scroll
2. **Process Transparency** - Behind-the-scenes content showing fabrication, team at work
3. **Dubai Positioning** - Emphasize regional presence and major client work (Meraas, Emaar, Nike)

---

## Site Structure (MVP)

### 1. Home Page

**Sections:**
- Hero: Dynamic project mosaic + tagline + primary CTA
- Stats bar: 25+ years | 500+ clients | 75,000+ sqft
- Services overview: 6 cards with icons, brief descriptions, links
- Featured projects: 3-4 highlight case studies with imagery
- Client logos: Trusted by Nike, Meraas, Emaar, GMG, etc.
- Testimonial (if available)
- CTA: "Let's create something" → Contact

### 2. About Us

**Sections:**
- Company story (established 1998, Dubai roots)
- Mission/values
- Team showcase (optional for MVP)
- Facility/capability highlight (75,000 sqft)
- Behind-the-scenes imagery

### 3. Services

**Individual service pages or sections:**
1. **Printing** - Large format, offset, digital
2. **Branding** - Mall, wall, retail, outdoor
3. **Events & Exhibitions** - Stands, activations, installations
4. **Design** - Creative, strategy, visual identity
5. **Fabrication** - 3D signage, custom builds
6. **Digital** - Screens, digital installations

**Each service includes:**
- Description
- Capabilities list
- Related project examples
- CTA to contact

### 4. Projects / Portfolio

**Features:**
- Filterable gallery (by service type)
- Lightbox for image viewing
- Project cards: image, client name, service tags
- Optional: brief case study format for hero projects

**Featured Projects:**
- Nike Beacon Store
- Dubai 30x30 Campaign
- Art of Guitar Showroom
- Retail fixtures & installations

### 5. Blog

**MVP scope:**
- Simple article listing
- Individual post pages
- Categories/tags
- Static content (no CMS)

### 6. Contact

**Elements:**
- Contact form (Netlify Forms)
  - Name, Email, Company, Service Interest, Message
- Phone: +971 4 283 8517
- Email: info@stream-advertising.com
- Location: Dubai, UAE (embedded map)
- Social links: LinkedIn, Instagram (@streamadvertising_llc)

---

## Features Checklist

### MVP (Phase 1)

- [x] Responsive design (mobile-first)
- [x] Contact form with Netlify Forms
- [x] Scroll animations (fade-in, slide-up)
- [x] Image gallery with lightbox
- [x] Project filtering
- [x] SEO meta tags & Open Graph
- [x] Performance optimization (Core Web Vitals)
- [x] Favicon & branding assets
- [x] 404 page
- [x] Analytics integration (Google Analytics or Plausible)

### Phase 2 (Future)

- [ ] Interactive timeline (25+ years history)
- [ ] Service constellation navigation
- [ ] Interactive RFP builder
- [ ] Video backgrounds/reels
- [ ] Multi-language (Arabic)
- [ ] CMS integration (for blog/portfolio updates)
- [ ] Client portal

---

## Content Requirements

### Copy Needed
- [ ] Homepage headline & taglines
- [ ] About us narrative
- [ ] Service descriptions (6)
- [ ] Project case studies (4-6)
- [ ] Blog posts (2-3 initial)

### Assets Needed
- [ ] High-res project photography
- [ ] Team photos (optional)
- [ ] Facility/workspace photos
- [ ] Client logos (with permission)
- [ ] Video clips (optional for hero)

---

## Performance Targets

| Metric | Target |
|--------|--------|
| Lighthouse Performance | > 90 |
| Lighthouse Accessibility | > 95 |
| First Contentful Paint | < 1.5s |
| Largest Contentful Paint | < 2.5s |
| Total page weight | < 2MB |

---

## Deployment

**Platform:** Netlify

**Setup:**
- Git-based deployment (main branch → production)
- Preview deploys for PRs
- Custom domain configuration
- SSL certificate (auto via Netlify)
- Form notifications to info@stream-advertising.com

---

## Project Milestones

### MVP Breakdown

1. **Setup & Scaffolding**
   - Astro project init
   - Tailwind configuration
   - Component library setup
   - Netlify config

2. **Design System**
   - Color tokens
   - Typography scale
   - Spacing system
   - Component styles (buttons, cards, etc.)

3. **Core Pages**
   - Home
   - About
   - Services (main + individual)
   - Projects
   - Contact

4. **Features**
   - Contact form
   - Gallery lightbox
   - Animations
   - Project filtering

5. **Content & Polish**
   - Content integration
   - Image optimization
   - SEO setup
   - Testing & QA

6. **Launch**
   - Netlify deployment
   - Domain configuration
   - Analytics setup
   - Go-live

---

## Notes

- Keep animations subtle and purposeful (no excessive motion)
- Prioritize image quality - this is a visual/creative agency
- Mobile experience is critical (potential clients browsing on-the-go)
- Fast load times reflect well on a production agency's capabilities
