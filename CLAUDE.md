# KAIJU NOIDS — agent instructions

## Goal
Build a genuinely playable, original 2D turn-based tactical strategy game in Godot 4.x, desktop/Steam first, landscape touch-friendly UI. Owner is a first-time developer. Favor small working builds over a vast speculative architecture. Read `docs/GAME_DESIGN.md`, `docs/CANON.md`, `docs/IMPLEMENTATION.md`, `docs/ART_DIRECTION.md` and `data/prototype_rules.json`.

## Authority
Latest creator corrections in this handoff supersede older browser prototypes, starter-kit mechanics and conflicting old Saga Bible text. CANON.md governs story/visual identity. GAME_DESIGN.md distinguishes creator decisions, proposed tuning and open questions. JSON is provisional tuning only; edit data rather than hardcode. If documents disagree, prefer locked creator rules and log the discrepancy. Do not invent canon. Do not silently expand scope.

## Non-negotiables
- Node ownership is the recruitment and recurring-income backbone. Every purchased support unit is produced ONLY on an owned, compatible, vacant production node. HQ alone cannot spawn arbitrary units. Starting units are scenario grants, not recruitment.
- Each node has a small elemental roster; any faction can conquer any node and access its corresponding roster. Fixed elements stay fixed, gray adaptive nodes may be converted. No flying/underwater support without Wind/Water node respectively; inherent commander powers are independent.
- DP budgets reserve commander roster, not instant deployment. Only one TERA mech initially active; other preassigned pilot/mech pairs require resources and an eligible node to enter. No army of free initial support units. Initial scout/Kaiju grant is a documented provisional interpretation.
- Primary resources: Biomass for biological faction, Engineering Points (EP) for TERA; Crowns historical term/funding flavor for now. Node income occurs once at turn start; no separate research currency in baseline. No negative balances or duplicated purchases.
- Kaiju have three normal evolution stages; stage, size and legacy rank are separate. TERA machines have chassis classes and engineering upgrades; NEVER biological evolution. True four-phase bio-organic Kaijunoids are a story exception, not a normal roster. Human Oni are not Japanese demons.
- Every permanent Legacy perk has a mandatory, visible drawback. Legacy-only permanent character archiving after successful full campaign. Ordinary mode cannot commit earned character power.
- Pass & Play local and single player; no networking in first release. Private handoff screen, no hidden-information leaks. Original IP; do not copy commercial game assets.
- Zamba is never a Kaiju; his forced Hollow Earth transformations cause war. Yahvey is never defeated by military during Forty Days of Ruin; finale is survival, not killing him.

## Workflow
Use typed GDScript and a deterministic authoritative rules engine separate from view. Implement milestones in order, preserve stable IDs and data-driven rules. Add tests for every critical rule. Run Godot headless tests when engine available; record actual commands/results. Maintain a changelog and novice run instructions. Never claim completed runtime tests if unavailable. Do not auto-install, publish, buy assets, send external data, or change unrelated files. Make local checkpoints if authorized. Begin with milestone A and get a playable build before attempting future features.
