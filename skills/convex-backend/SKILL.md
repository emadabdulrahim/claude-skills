---
name: convex-backend
description: Build Convex backends from scratch through production. Full lifecycle - schema design, functions, authentication, realtime, optimization, deployment. Covers best practices, convex-helpers patterns, and TypeScript integration.
---

<essential_principles>

<principle name="thin-endpoints-rich-helpers">
Treat `query`, `mutation`, `action` wrappers as thin API endpoints. Put most logic in plain TypeScript helpers under `convex/model/` or `convex/lib/`, and call those from endpoints.

```typescript
// convex/model/users.ts - rich helper
export async function getUserWithProfile(ctx: QueryCtx, userId: Id<"users">) {
  const user = await ctx.db.get(userId)
  if (!user) return null
  const profile = await ctx.db
    .query("profiles")
    .withIndex("by_userId", (q) => q.eq("userId", userId))
    .unique()
  return { ...user, profile }
}

// convex/users.ts - thin endpoint
export const get = query({
  args: { userId: v.id("users") },
  handler: async (ctx, { userId }) => {
    return getUserWithProfile(ctx, userId)
  },
})
```

</principle>

<principle name="custom-function-builders">
Never import `query`, `mutation`, `action` directly from `./_generated/server` in feature code. Create custom builders with authentication and wrap `ctx.db` for row-level security.

```typescript
// convex/functions.ts
import {
  customQuery,
  customMutation,
} from "convex-helpers/server/customFunctions"
import {
  query as baseQuery,
  mutation as baseMutation,
} from "./_generated/server"

export const query = customQuery(baseQuery, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    return { ctx: { ...ctx, user }, args: {} }
  },
})

// All app endpoints import from here, not _generated/server
```

</principle>

<principle name="validators-not-types">
Never hand-roll types that duplicate validators. Define validators in `schema.ts` and reuse via schema introspection or `convex-helpers/validators`.

```typescript
// schema.ts
export const userFields = {
  name: v.string(),
  email: v.string(),
  role: v.union(v.literal("admin"), v.literal("user")),
}

export default defineSchema({
  users: defineTable(userFields).index("by_email", ["email"]),
})

// functions.ts - reuse validators
import schema from "./schema"
const { name, email } = schema.tables.users.validator.fields

export const create = mutation({
  args: { name, email },
  handler: async (ctx, args) => {
    /* ... */
  },
})
```

</principle>

<principle name="indexes-not-filters">
Use `.withIndex()` for all queries on large tables. Never use `.filter()` on unbounded queries or `.collect()` without limits on potentially large result sets.

```typescript
// BAD - scans entire table
const movies = await ctx.db.query("movies").collect()
const spielberg = movies.filter((m) => m.director === "Steven Spielberg")

// GOOD - uses index
const spielberg = await ctx.db
  .query("movies")
  .withIndex("by_director", (q) => q.eq("director", "Steven Spielberg"))
  .collect()
```

</principle>

<principle name="queries-over-actions">
Prefer queries/mutations over actions. Only use actions for external APIs, long-running workflows, or Node.js-specific packages. Actions cannot directly access the database and are not transactional.
</principle>

</essential_principles>

<intake>
**What would you like to do?**

1. Build a new Convex backend
2. Design/modify schema
3. Write functions (queries/mutations/actions)
4. Add authentication
5. Add HTTP endpoints or webhooks
6. Add file storage
7. Add scheduled functions (cron/delayed)
8. Debug functions
9. Optimize performance
10. Write tests
11. Deploy to production
12. Something else

**Wait for response before proceeding.**
</intake>

<routing>
| Response | Workflow |
|----------|----------|
| 1, "new", "create", "start", "setup" | `workflows/build-new-backend.md` |
| 2, "schema", "table", "index", "validator" | `workflows/design-schema.md` |
| 3, "query", "mutation", "action", "function" | `workflows/write-functions.md` |
| 4, "auth", "login", "user", "clerk", "convex auth" | `workflows/add-authentication.md` |
| 5, "http", "webhook", "api", "endpoint" | `workflows/add-http-endpoints.md` |
| 6, "file", "upload", "storage", "image" | `workflows/add-file-storage.md` |
| 7, "schedule", "cron", "delayed", "timer" | `workflows/add-scheduled-functions.md` |
| 8, "debug", "error", "fix", "broken", "not working" | `workflows/debug-functions.md` |
| 9, "slow", "optimize", "performance", "fast" | `workflows/optimize-performance.md` |
| 10, "test", "testing", "vitest" | `workflows/write-tests.md` |
| 11, "deploy", "production", "ship", "release" | `workflows/deploy-production.md` |
| 12, other | Clarify intent, then select workflow or references |

**After reading the workflow, follow it exactly.**
</routing>

<verification_loop>
After every change to Convex code:

```bash
# 1. Does it typecheck?
npx tsc --noEmit

# 2. Does it deploy?
npx convex dev  # or npx convex deploy for production

# 3. Check dashboard for errors
# https://dashboard.convex.dev
```

Report to user:

- "TypeScript: OK" or list errors
- "Convex sync: OK" or list deployment errors
- "Ready for testing in dashboard"
  </verification_loop>

<reference_index>

**Schema & Data:**

- `references/schema-design.md` - Tables, validators, indexes, field types
- `references/typescript-patterns.md` - Doc, Id, Infer, generated code

**Functions:**

- `references/functions.md` - Query, mutation, action patterns
- `references/code-organization.md` - Project structure, helpers, imports
- `references/naming-conventions.md` - Function and variable naming

**Features:**

- `references/authentication.md` - Auth providers, access control patterns
- `references/realtime.md` - Subscriptions, optimistic updates, TanStack Query, SSR
- `references/convex-helpers.md` - Custom functions, relationships, triggers, streams, Hono, CORS, pagination
- `references/components.md` - Convex Components API, registration, isolation

**Quality:**

- `references/error-handling.md` - ConvexError, application errors
- `references/best-practices.md` - Security, performance, organization
- `references/anti-patterns.md` - Common mistakes to avoid

</reference_index>

<workflows_index>
| File | Purpose |
|------|---------|
| build-new-backend.md | Set up new Convex project from scratch |
| design-schema.md | Design tables, validators, indexes |
| write-functions.md | Create queries, mutations, actions |
| add-authentication.md | Integrate auth providers |
| add-http-endpoints.md | HTTP actions, webhooks, Hono routing, CORS |
| add-file-storage.md | Implement file upload and serving |
| add-scheduled-functions.md | Cron jobs, delayed tasks, scheduling args |
| debug-functions.md | Debug and troubleshoot functions |
| optimize-performance.md | Optimize queries, indexes, throughput |
| write-tests.md | Test Convex functions |
| deploy-production.md | Deploy and manage production |
</workflows_index>
