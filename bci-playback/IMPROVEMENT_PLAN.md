# BCI-VR Research Platform Enhancement Plan

## Executive Summary

Transform the current BCI playback tool into a comprehensive research platform for VR studies with:
- Pre/Post validated questionnaires
- Real-time BCI tracking during VR
- Multi-participant study management
- Research-grade analytics and export

---

## Current Workflow Vision

```
┌─────────────────────────────────────────────────────────────────────┐
│                        RESEARCH SESSION FLOW                         │
├─────────────────────────────────────────────────────────────────────┤
│                                                                      │
│  ┌──────────┐   ┌──────────┐   ┌──────────┐   ┌──────────┐         │
│  │ ONBOARD  │ → │  PRE-Q   │ → │ VR + BCI │ → │  POST-Q  │ → END   │
│  │          │   │          │   │          │   │          │         │
│  │ Consent  │   │ SSQ      │   │ Realtime │   │ SSQ      │         │
│  │ Demo-    │   │ PANAS    │   │ Events   │   │ IPQ      │         │
│  │ graphics │   │ Baseline │   │ Markers  │   │ FSS      │         │
│  │          │   │          │   │          │   │ NASA-TLX │         │
│  └──────────┘   └──────────┘   └──────────┘   └──────────┘         │
│                                                                      │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Phase 1: Foundation & Data Architecture (Week 1-2)

### 1.1 Add TypeScript Support
```bash
npm install -D typescript @types/react @types/node
```

Create `/src/types/index.ts` with entity definitions:
- Study, Participant, Session
- QuestionnaireResponse, BCIRecording, BCIDataPoint
- EventMarker, VREvent

### 1.2 Migrate to IndexedDB (Dexie.js)
```bash
npm install dexie
```

**Why**: localStorage has 5MB limit, IndexedDB can handle GB-scale research data.

**Schema**:
```javascript
studies: 'id, status, createdAt'
participants: 'id, studyId, code'
sessions: 'id, participantId, studyId, status'
bciRecordings: 'id, sessionId'
bciDataPoints: 'id, recordingId, timestamp' // Millions of points
eventMarkers: 'id, sessionId, eventType'
questionnaireResponses: 'id, sessionId, timing'
```

### 1.3 Restructure State Management

**New Store Architecture**:
```
/src/stores
  /slices
    studySlice.js        # Study CRUD
    participantSlice.js  # Participant management
    sessionSlice.js      # Session workflow
    questionnaireSlice.js # Questionnaire state
    bciSlice.js          # Real-time BCI data
    playbackSlice.js     # Existing playback
    uiSlice.js           # Theme, modals
  index.js               # Combined store
```

---

## Phase 2: Questionnaire System (Week 3-4)

### 2.1 Validated Research Scales

| Scale | Purpose | Items | Timing |
|-------|---------|-------|--------|
| **SSQ** | Simulator Sickness | 16 items | Pre & Post |
| **IPQ** | VR Presence/Immersion | 14 items | Post |
| **FSS** | Flow State | 36 items | Post |
| **NASA-TLX** | Cognitive Workload | 6 scales | Post |
| **PANAS** | Mood/Affect | 20 items | Pre & Post |
| **Demographics** | Participant info | Custom | Pre |

### 2.2 Question Types to Implement

```javascript
const QUESTION_TYPES = {
  LIKERT: 'likert',           // 5-7 point scale
  SLIDER: 'slider',           // Continuous 0-100
  MULTIPLE_CHOICE: 'multiple_choice',
  MULTI_SELECT: 'multi_select',
  TEXT: 'text',
  NUMERIC: 'numeric',
  VAS: 'vas'                  // Visual Analog Scale
};
```

### 2.3 Accessibility Features (Post-VR)

Users may have VR aftereffects, so post-questionnaire needs:
- **Large touch targets** (56px minimum)
- **High contrast mode**
- **Adjustable font sizes** (4 levels)
- **Reduced motion**
- **Progress indicators**
- **Auto-save**

### 2.4 File Structure

```
/src/questionnaires
  /configs
    /scales
      ssq.config.js        # SSQ items + scoring
      ipq.config.js        # IPQ items + scoring
      fss.config.js        # FSS items + scoring
      nasatlx.config.js    # NASA-TLX items
      panas.config.js      # PANAS items
      demographics.config.js
    /sessions
      preSession.config.js
      postSession.config.js
  /components
    QuestionRenderer.jsx
    LikertScale.jsx
    SliderQuestion.jsx
    QuestionnaireProgress.jsx
  /stores
    useQuestionnaireStore.js
  /utils
    scoringAlgorithms.js
```

---

## Phase 3: Study & Participant Management (Week 5-6)

### 3.1 Study Protocol System

```javascript
const studyProtocol = {
  id: 'vr-attention-2024',
  name: 'VR Attention Study',
  phases: [
    { id: 'consent', type: 'onboarding', duration: 120 },
    { id: 'demographics', type: 'questionnaire', config: 'demographics' },
    { id: 'pre-q', type: 'questionnaire', config: 'preSession' },
    { id: 'baseline', type: 'rest', duration: 60 },
    { id: 'vr', type: 'vr_session', duration: 600 },
    { id: 'post-q', type: 'questionnaire', config: 'postSession' },
  ],
  settings: {
    requireDemographics: true,
    anonymizeData: false,
    autoSaveInterval: 10,
  }
};
```

### 3.2 Participant Management

- **Anonymous IDs**: Generate codes like `P-2024-A7X3`
- **Consent tracking**: Store consent timestamp & version
- **Demographics**: Age range, gender, VR experience, handedness
- **Session history**: Track multiple sessions per participant

### 3.3 New Pages

```
/study              # Study selection/creation
/study/new          # Create new study
/study/:id          # Study dashboard
/study/:id/run      # Active session workflow
/participants       # Participant list
/participants/:id   # Individual participant view
```

---

## Phase 4: Real-Time BCI Integration (Week 7-8)

### 4.1 Device Connection Service

Support for:
- **NeuroSky MindWave** (via ThinkGear Connector WebSocket)
- **Muse** (via Web Bluetooth API)
- **OpenBCI** (via serial bridge)

```javascript
// WebSocket connection to ThinkGear Connector
const ws = new WebSocket('ws://localhost:13854');
ws.send(JSON.stringify({ enableRawOutput: false, format: 'Json' }));
```

### 4.2 Real-Time Data Pipeline

```
BCI Device → WebSocket → Data Processor → Zustand Buffer → IndexedDB (batched)
                              ↓
                        React Charts (throttled)
```

**Buffer Strategy**:
- Keep 100 points in memory
- Batch write to IndexedDB every 100 points
- Throttle UI updates to 100ms

### 4.3 Event Markers

Allow marking events during VR session:
- **Manual markers**: Researcher clicks button
- **VR integration**: WebSocket from Unity/Unreal
- **Auto-detection**: Sudden spikes in attention/meditation

```javascript
const EVENT_TYPES = {
  VR_START: 'vr_start',
  VR_END: 'vr_end',
  SCENE_CHANGE: 'scene_change',
  USER_ACTION: 'user_action',
  STIMULUS_ONSET: 'stimulus_onset',
  ARTIFACT: 'artifact',
  ANNOTATION: 'annotation'
};
```

### 4.4 VR-BCI Sync Bridge (Optional)

WebSocket server for Unity/Unreal to:
- Send event markers with timestamps
- Query current BCI metrics for biofeedback
- Receive real-time attention/meditation for adaptive VR

---

## Phase 5: Advanced Analytics (Week 9-10)

### 5.1 Statistical Analysis

**Descriptive Stats**:
- Mean, Median, SD, IQR
- Skewness, Kurtosis
- 95% Confidence Intervals
- Normality assessment

**Pre-Post Comparison**:
- Paired t-test (parametric)
- Wilcoxon signed-rank (non-parametric)
- Cohen's d effect size with interpretation

**Correlation Analysis**:
- Pearson (linear)
- Spearman (monotonic)
- BCI metrics vs questionnaire scores

### 5.2 BCI-Specific Indices

| Index | Formula | Interpretation |
|-------|---------|----------------|
| **Engagement** | Beta / (Alpha + Theta) | Higher = more engaged |
| **Cognitive Load** | Theta / Alpha | Higher = more mental effort |
| **Relaxation** | Alpha / (Beta + Gamma) | Higher = more relaxed |
| **Drowsiness** | (Theta + Delta) / Beta | Higher = more drowsy |

### 5.3 Cognitive State Detection

Classify each moment into states:
- **Flow State**: High attention (>60) + moderate meditation (40-70)
- **Deep Focus**: High attention (>70) + low meditation (<40)
- **Meditation**: Low attention (<40) + high meditation (>70)
- **Relaxed Alert**: Moderate both (40-60)
- **Drowsy**: Low both (<40)

Track:
- Dominant state per session
- State transitions (flow entry/exit)
- Time in each state

### 5.4 Event-Related Analysis

For each marked event:
- Extract window: 5 seconds before → 10 seconds after
- Calculate baseline (pre-event average)
- Calculate event response (post-event change)
- Statistical comparison

---

## Phase 6: Export & Reporting (Week 11-12)

### 6.1 Export Formats

| Format | Use Case |
|--------|----------|
| **JSON** | Full data with metadata |
| **CSV** | Raw data for Excel/SPSS |
| **BIDS** | Neuroimaging standard |
| **R/Python Script** | Pre-configured analysis |

### 6.2 BIDS Export Structure

```
/study-name
  dataset_description.json
  participants.tsv
  /sub-P001
    /ses-01
      /eeg
        sub-P001_ses-01_eeg.tsv
        sub-P001_ses-01_events.tsv
        sub-P001_ses-01_eeg.json
```

### 6.3 Research Report Generator

Auto-generate:
- Methods paragraph for papers
- Summary statistics table (APA format)
- Key findings with effect sizes
- Charts as publication-ready images

---

## Innovative Features (From Brainstorming)

### High-Impact Ideas

1. **Cyber-Sickness Sentinel**
   - Real-time algorithm monitoring sickness indicators
   - Alert researcher if participant approaching threshold
   - Safe session termination

2. **Video-Sync Playback**
   - Import VR screen recording
   - Sync with BCI timeline
   - See exactly what caused brain responses

3. **Automated Baseline Normalization**
   - Force resting baseline recording
   - Calculate relative power (ERD/ERS)
   - Enable valid cross-participant comparison

4. **Biofeedback API**
   - Expose real-time metrics endpoint
   - VR can query and adapt environment
   - Enable closed-loop experiments

5. **"Blind" Data Collection Mode**
   - Hide metrics from researcher during collection
   - Prevent unconscious bias
   - Strengthen methodological validity

6. **R/Python Script Generator**
   - Export button generates analysis script
   - Pre-configured to load data
   - Hands off to proper statistical tools

---

## File Structure (Final)

```
/src
  /components
    /common          # Shared UI
    /layout          # Navigation
    /study           # Study management
    /participant     # Participant forms
    /session         # Session controls
    /questionnaire   # Question renderers
    /bci             # BCI components
    /playback        # Existing playback
    /analytics       # Charts & stats
    /compare         # Session comparison

  /database
    schema.js        # Dexie schema
    /repositories    # Data access

  /hooks
    useRealtimeBCI.js
    useStudyWorkflow.js
    useQuestionnaire.js

  /pages
    Home.jsx
    Studies.jsx
    Participants.jsx
    Session.jsx
    Questionnaire.jsx
    Playback.jsx
    Analytics.jsx
    Compare.jsx
    Help.jsx

  /services
    /bci             # Device connection
    /export          # Export services
    /protocol        # Study protocols
    /analytics       # Statistical analysis

  /stores
    /slices          # Modular stores

  /questionnaires
    /configs         # Scale configurations
    /components      # Question renderers

  /types             # TypeScript definitions

  /utils
    statistics.js
    timeSeries.js
    correlation.js
    bciIndices.js
    exportUtils.js
```

---

## Implementation Priority

### Must Have (MVP)
1. Pre/Post questionnaire system with SSQ, IPQ
2. Participant ID generation & management
3. Session workflow (onboard → pre → VR → post)
4. Basic analytics (descriptive stats, pre-post comparison)
5. JSON/CSV export

### Should Have
1. Full validated scales (FSS, NASA-TLX, PANAS)
2. Real-time BCI connection (NeuroSky)
3. Event markers during session
4. BCI-specific indices
5. BIDS export

### Nice to Have
1. Video sync playback
2. Cyber-sickness sentinel
3. Biofeedback API for VR
4. Multi-device support (Muse, OpenBCI)
5. Cloud sync (Supabase)

---

## Estimated Timeline

| Phase | Weeks | Effort |
|-------|-------|--------|
| 1. Foundation | 2 | 40 hrs |
| 2. Questionnaires | 2 | 60 hrs |
| 3. Study Management | 2 | 50 hrs |
| 4. Real-Time BCI | 2 | 60 hrs |
| 5. Analytics | 2 | 50 hrs |
| 6. Export & Polish | 2 | 40 hrs |
| **Total** | **12** | **300 hrs** |

---

## Next Steps

1. Review this plan and prioritize features
2. Decide on MVP scope
3. Set up TypeScript configuration
4. Begin Phase 1: Database migration


