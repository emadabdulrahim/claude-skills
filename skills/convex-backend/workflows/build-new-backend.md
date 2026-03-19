# Workflow: Build New Convex Backend

<required_reading>
**Read these reference files NOW before building:**

1. references/code-organization.md
2. references/schema-design.md
3. references/naming-conventions.md
   </required_reading>

<process>
## Step 1: Initialize Convex Project

If starting from scratch:

```bash
npm create convex@latest
# or add to existing project:
npm install convex
npx convex init
```

This creates:

- `convex/` directory for backend code
- `convex/_generated/` for auto-generated types
- `.env.local` with `CONVEX_DEPLOYMENT`

## Step 2: Set Up Project Structure

Create the recommended directory structure:

```bash
mkdir -p convex/model convex/lib
```

Create custom function builders in `convex/functions.ts`:

```typescript
import {
  customQuery,
  customMutation,
} from "convex-helpers/server/customFunctions"
import {
  query as baseQuery,
  mutation as baseMutation,
} from "./_generated/server"
import { getCurrentUser } from "./lib/auth"

export const query = customQuery(baseQuery, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    return { ctx: { ...ctx, user }, args: {} }
  },
})

export const mutation = customMutation(baseMutation, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    if (!user) throw new Error("Authentication required")
    return { ctx: { ...ctx, user }, args: {} }
  },
})

// Re-export for actions (no custom wrapper needed usually)
export {
  action,
  internalAction,
  internalQuery,
  internalMutation,
} from "./_generated/server"
```

Create auth helper in `convex/lib/auth.ts`:

```typescript
import { QueryCtx } from "../_generated/server"
import { Doc } from "../_generated/dataModel"

export async function getCurrentUser(
  ctx: QueryCtx
): Promise<Doc<"users"> | null> {
  const identity = await ctx.auth.getUserIdentity()
  if (!identity) return null

  return ctx.db
    .query("users")
    .withIndex("by_tokenId", (q) => q.eq("tokenId", identity.tokenIdentifier))
    .unique()
}
```

## Step 3: Define Schema

Create `convex/schema.ts` with your data model:

```typescript
import { defineSchema, defineTable } from "convex/server"
import { v } from "convex/values"

// Export field validators for reuse
export const userFields = {
  tokenId: v.string(),
  name: v.string(),
  email: v.string(),
  role: v.union(v.literal("admin"), v.literal("user")),
}

export default defineSchema({
  users: defineTable(userFields)
    .index("by_tokenId", ["tokenId"])
    .index("by_email", ["email"]),

  // Add your tables here
})
```

## Step 4: Create First Endpoints

Create your first feature file, e.g., `convex/users.ts`:

```typescript
import { query, mutation } from "./functions"
import { v } from "convex/values"

export const getMe = query({
  args: {},
  handler: async (ctx) => {
    return ctx.user
  },
})

export const updateProfile = mutation({
  args: {
    name: v.optional(v.string()),
  },
  handler: async (ctx, { name }) => {
    if (name) {
      await ctx.db.patch(ctx.user._id, { name })
    }
    return ctx.db.get(ctx.user._id)
  },
})
```

## Step 5: Install Dependencies

```bash
npm install convex-helpers
```

## Step 6: Start Development Server

```bash
npx convex dev
```

This will:

- Deploy your schema and functions
- Generate types in `_generated/`
- Watch for changes and redeploy

## Step 7: Verify Setup

1. Check dashboard: https://dashboard.convex.dev
2. Verify tables exist in Data tab
3. Test functions in Functions tab
4. Check for any errors in Logs tab

</process>

<success_criteria>
Setup is complete when:

- [ ] `npx convex dev` runs without errors
- [ ] Schema deployed and visible in dashboard
- [ ] Custom function builders created in `functions.ts`
- [ ] Auth helper created in `lib/auth.ts`
- [ ] At least one endpoint works
- [ ] Generated types available in `_generated/`
- [ ] Project structure follows recommended layout
      </success_criteria>

<next_steps>
After setup, typically:

1. **Add authentication** → `workflows/add-authentication.md`
2. **Design full schema** → `workflows/design-schema.md`
3. **Write more functions** → `workflows/write-functions.md`
   </next_steps>
