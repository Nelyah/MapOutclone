# Learning Reflection Command

Reflect on what you've learned during this conversation and document it if valuable.

## Your Task

1. **Identify learnings** from this conversation:
   - Gotchas: Non-obvious behaviors that caused issues
   - Patterns: Reusable approaches that worked well
   - Decisions: Architectural choices with important rationale
   - Debugging insights: How issues were diagnosed and fixed

2. **Evaluate each learning** - is it worth documenting?
   - Would it save time for a future AI session?
   - Is it specific to this codebase (not general programming)?
   - Would forgetting it cause repeated mistakes?

3. **If worth documenting**, choose the type:
   | Type | Location | Use When |
   |------|----------|----------|
   | ADR | `docs/ai-learnings/decisions/NNN-*.md` | Explaining WHY something is the way it is |
   | Pattern | `docs/ai-learnings/patterns/*.md` | Step-by-step guide for recurring tasks |
   | ARCHITECTURE.md | Root file | Core mental model needs updating |

4. **Create the documentation**:
   - For ADRs: Check `docs/ai-learnings/decisions/` for next number, create file, update `docs/ai-learnings/README.md` table
   - For Patterns: Create in `docs/ai-learnings/patterns/`, update README list
   - For ARCHITECTURE.md: Edit the existing file

5. **Report** what you found and what (if anything) you documented.

## ADR Template

```markdown
# ADR-NNN: Title

## Status
Accepted

## Context
[What led to this decision?]

## Decision
[What was decided and why?]

## Consequences
### Positive
- [Benefits]

### Negative
- [Trade-offs]

## Related
- [Links to code files]
```

## Pattern Template

```markdown
# Pattern: Title

## When to Use
[The situation]

## Steps
1. First step
2. Second step

## Example
[Code or workflow]

## Gotchas
- [Mistakes to avoid]
```

## Examples Worth Documenting
- "MapLibre cache keys are sensitive to timestamps" → ADR
- "How to add a new overlay" → Pattern

## NOT Worth Documenting
- General Swift/SwiftUI knowledge
- One-off debugging that won't recur
- User preferences (not architectural)
