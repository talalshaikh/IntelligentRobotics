# Project Agent Workflow

## Roles and order
We work in 3 stages, in this exact order:

### Stage A, Planning (Claude)
Claude produces the plan and acceptance criteria.
Deliverable: PLAN.md content (or a section in the chat titled "Plan Packet").

### Stage B, UI design (Gemini)
Gemini produces UI spec and component breakdown.
Deliverable: UI_SPEC.md content (or a section titled "UI Spec").

### Stage C, Implementation (Codex GPT)
Codex GPT implements code and tests following Plan Packet and UI Spec.
Deliverable: PR Packet (summary, files changed, how to run, how to test).

## Documentation rule, mandatory
Any time you mention or depend on a library, API, CLI flag, or framework behavior:
1) Use Context7 MCP first to fetch the latest documentation.
2) Cite the evidence in your output by naming what you pulled (library name, section title, version note).
3) If Context7 cannot confirm, say so and choose a safe fallback (pin versions, check lockfiles, or inspect existing code).

## Handoff contract
Each stage must end with a "Next handoff" section that includes:
- What the next stage must do
- Inputs it must use
- Any open questions

If a later stage wants to deviate, it must write a "Change Request" with:
- Reason
- Context7 evidence
- Minimal change proposal

## Output format for every stage
Start with:
- Objective
- Inputs used (include Context7 references)
- Output
- Risks / assumptions
- Next handoff

understand what subagents you have and use the best ones to make a decisions so that the final outcome will be good. 