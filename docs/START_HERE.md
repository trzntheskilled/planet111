# KAIJU NOIDS: THE GREAT SURFACE WAR
**Planet 111 Studio | Development handoff v0.4 | 2026-12-10**

## Andre: how to begin
1. Extract this ZIP into a new local folder. Keep a backup of the original ZIP.
2. Install Godot 4.x (standard edition) from https://godotengine.org/download/ and Claude Code using its official instructions at https://code.claude.com/docs/en/overview. Git is recommended. No paid game engine is required.
3. Open a terminal in the extracted project folder. Start Claude Code (`claude`) or open this folder in your Claude Code environment. Allow access to this project folder only; do not provide passwords or broad access to unrelated files.
4. Send the text from `FIRST_PROMPT.md` to Claude. Ask it to build the first playable milestone rather than write another design document.
5. When Claude produces `project.godot`, import/open it in Godot and press F6 for the current scene or F5 for the main game. Follow the actual run instructions Claude creates. Play and report what feels wrong before expanding scope.

## Package map
- `CLAUDE.md`: authoritative coding-agent instructions and priority rules.
- `FIRST_PROMPT.md`: copy/paste kickoff instruction.
- `docs/GAME_DESIGN.md`: consolidated gameplay design, including new node-only production and reserve deployment rules.
- `docs/CANON.md`: current author-approved story direction and terminology, plus clear open questions.
- `docs/IMPLEMENTATION.md`: architecture, milestone sequence and acceptance tests.
- `docs/ART_DIRECTION.md`: reference guide and known art limitations.
- `data/prototype_rules.json`: proposed machine-readable starting balance, not final balance.
- `assets/`: draft sprites, terrain tiles and original UI concept art.

**Status:** This is a development handoff, not a runnable Godot project. Chat prototypes 0.1–0.3 demonstrated the concept; their old deployment and recruitment mechanics are superseded. Earlier starter-kit JSON and rules are deliberately excluded to prevent conflicting mechanics. Existing art is reused as draft art only. No Claude session has been started by ChatGPT.
