# Session Learning Skill

Extract and preserve learning moments from a Claude session as structured notes in Moody's Obsidian vault.

This skill is different from `/session-save`. Session-save captures **what happened** (context, files, decisions). Session-learning captures **what I now understand that I didn't before** (mental models, patterns, foundational knowledge, reframings).

## Why This Exists

The gap between senior and principal is not about knowing more — it's about having a dense, connected web of mental models that lets you instantly map new problems onto existing patterns. This skill builds that web over time by capturing insights before they evaporate.

## Vault Location

`/Users/emadabdulrahim/Documents/Obsidian Vault`

Also stored at `~/.claude/obsidian.json`:
```json
{ "vaultPath": "/Users/emadabdulrahim/Documents/Obsidian Vault" }
```

Learnings go to: `Resources/Learnings/`

## Learning Categories

Each learning falls into one of these categories:

### mental-model
"I discovered that X is actually a Y."
Naming a concept or pattern. Examples: event system, pub-sub, boundary pattern, state machine, optimistic updates. The power is in having the vocabulary — once you can name it, you can reason about it, communicate it, and recognize it next time.

### foundational-gap
"I realized I don't deeply understand X at the level I should."
A gap in core knowledge that surfaced through practical work. Examples: how image encoding actually works (surfaced while working with shaders), how the browser event loop really functions, what TCP does under the hood. These become a study queue — things to learn deeply, not just use.

### reframing
"I was thinking about this as X, but it's actually Y."
A shift in how you define or see a problem. Examples: "I thought this was a rendering bug but it's actually a data flow problem," "I was building a custom solution but this is actually the observer pattern." The reframing itself is the insight.

### trade-off
"Now I understand why A over B in context C."
Understanding the real cost of a choice, not just the outcome. Examples: why server components over client components for this case, why eventual consistency is acceptable here, why the simpler architecture wins despite less flexibility.

## Confidence Levels

Each learning gets a confidence level that tracks depth of understanding:

- **emerging** — Just discovered. Can describe it but couldn't teach it or apply it to a novel problem yet.
- **solid** — Understand it well enough to explain clearly, apply it in new contexts, and make decisions based on it.
- **deep** — Can teach it, debug novel problems with it, see non-obvious connections, and have strong opinions about when it does and doesn't apply.

The senior → principal arc is moving learnings from `emerging` to `deep`. Revisit notes and update confidence as understanding grows.

## Steps to Execute

### 1. Mine the conversation for learning moments

Review the full session and identify moments where:
- A new concept or pattern was named or discovered
- A foundational gap was exposed (something that should be understood more deeply)
- A problem was reframed — the way of thinking about it shifted
- A trade-off became clear — not just "we chose X" but *why* X over Y

Be selective. Not every session has learnings. Not every decision is an insight. Look for the things that, if Moody could recall them instantly in 6 months, would make him meaningfully better at his work.

Typically a session has 0–3 real learning moments. Don't force it. Quality over quantity.

### 2. Propose what you found

Before writing notes, tell the user what you identified:

> I found 2 learning moments in this session:
> 1. **[Title]** (mental-model) — [one sentence]
> 2. **[Title]** (foundational-gap) — [one sentence]
>
> Want me to write these up, adjust, or skip any?

Wait for confirmation. The user might add context, refine, or point out something you missed.

### 3. Write each learning note

For each confirmed learning, create a file at:
```
$VAULT/Resources/Learnings/[Title].md
```

File naming: Use the concept name as the title, not a date. These are reference notes, not logs.
- Good: `Event Systems.md`, `Image Encoding and Bitmaps.md`, `Boundary Patterns.md`
- Bad: `2026-02-18 - Learning about events.md`

Use this structure:

```markdown
---
date: YYYY-MM-DD
type: learning
category: mental-model | foundational-gap | reframing | trade-off
domain: [area1, area2]
project: ProjectName (if applicable)
confidence: emerging | solid | deep
tags: [learning, domain-tags]
---

# Title

## One-Liner
> A single sentence that captures the insight. Write it like you're explaining it to a sharp colleague over coffee.

## The Insight
What I now understand that I didn't before. Write this clearly enough to teach someone.

This is the most important section. It should:
- Use Moody's voice and perspective (first person is fine)
- Be concrete, not abstract — use the actual problem that surfaced this
- Explain the *why*, not just the *what*
- Be honest about the edges of understanding ("I think X works this way, but I'm not sure about Y yet")

If it's a **mental-model**: Name the pattern, explain what it is, give examples of where it applies, explain what it helps you see that you couldn't before.

If it's a **foundational-gap**: Describe what's known vs unknown, explain why it matters for the work, outline what deeper understanding would unlock.

If it's a **reframing**: Describe the before/after mental shift, explain what the old framing missed, explain what the new framing reveals.

If it's a **trade-off**: Name both options clearly, explain the real costs of each, describe the context that tips the decision, note when the answer would flip.

## Where This Came Up
The specific problem or session that surfaced this learning. Link to the session note if one exists.
- Session: [[YYYY-MM-DD - Session Title]]
- Context: What I was working on when this surfaced.

## Why It Matters
How does understanding this change my approach? What decisions does it inform? Why is this worth remembering six months from now?

## Connected Concepts
Link to other learning notes, project contexts, or resources in the vault that relate. This builds the web over time.
- [[Related Concept 1]]
- [[Related Concept 2]]

## Dig Deeper
Specific things to investigate to move confidence from emerging → solid → deep.
These should be concrete and actionable, not vague.
- [ ] Good: "Read the PNG spec to understand chunk-based encoding"
- [ ] Bad: "Learn more about images"
```

### 4. Update existing notes if applicable

If a learning note for this concept already exists:
- DO NOT create a duplicate
- Instead, update the existing note:
  - Add new context to "Where This Came Up"
  - Deepen "The Insight" with new understanding
  - Update confidence level if it's grown
  - Add new "Dig Deeper" items or check off resolved ones
  - Add new "Connected Concepts"

This is important — learning compounds through revisitation. Updating a note is often more valuable than creating a new one.

### 5. Confirm to user

Tell the user what was written or updated:

> ✅ Learning captured:
> - **Event Systems** (mental-model, emerging) → `Resources/Learnings/Event Systems.md`
>   Dig deeper: [list top 1-2 items]
>
> Connected to: [[Batch Banana Context]]

## Domain Tags

Use specific, consistent domain tags. Examples:
- `graphics`, `webgl`, `shaders`, `images` — visual/rendering
- `architecture`, `patterns`, `state-management` — systems design
- `react`, `nextjs`, `typescript` — framework-specific
- `performance`, `optimization` — efficiency
- `ux`, `design-systems`, `interaction` — design engineering
- `data-flow`, `apis`, `networking` — data/communication
- `devtools`, `debugging`, `testing` — workflow

## Important Notes

- **Quality over quantity.** A vault with 20 deep, well-written learning notes is infinitely more valuable than 200 shallow ones.
- **Naming matters.** The title of a learning note should be the concept name — something you'd search for. "Optimistic Updates" not "What I learned about data."
- **The one-liner is your index.** When scanning notes quickly, the one-liner should immediately remind you of the insight.
- **Dig Deeper is your curriculum.** Reviewing these items periodically turns scattered exposure into deep knowledge.
- **Update confidence honestly.** Moving from `emerging` to `solid` means you could whiteboard this for a colleague. `Deep` means you could write a blog post or give a talk.
- **This compounds.** Each note is a node. Connected Concepts are edges. Over months, this becomes a personal knowledge graph that makes you faster, sharper, and more articulate — the defining traits of a principal engineer.
