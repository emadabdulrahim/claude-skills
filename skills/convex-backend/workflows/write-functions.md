# Workflow: Write Convex Functions

<required_reading>
**Read these reference files NOW before writing functions:**

1. references/functions.md
2. references/code-organization.md
3. references/naming-conventions.md
4. references/convex-helpers.md
   </required_reading>

<process>
## Step 1: Identify Function Type

| Need                             | Function Type |
| -------------------------------- | ------------- |
| Read data, reactive updates      | Query         |
| Write data, transactions         | Mutation      |
| External APIs, long tasks        | Action        |
| Server-only, not client-callable | Internal      |

## Step 2: Create Helper First (If Complex)

For non-trivial logic, write a helper in `convex/model/`:

```typescript
// convex/model/messages.ts
import { QueryCtx, MutationCtx } from "../_generated/server"
import { Doc, Id } from "../_generated/dataModel"

export async function getMessageWithAuthor(
  ctx: QueryCtx,
  messageId: Id<"messages">
) {
  const message = await ctx.db.get("messages", messageId)
  if (!message) return null

  const author = await ctx.db.get("users", message.authorId)
  return { ...message, author }
}

export async function sendMessage(
  ctx: MutationCtx & { user: Doc<"users"> },
  { channelId, body }: { channelId: Id<"channels">; body: string }
) {
  // Verify membership
  const membership = await ctx.db
    .query("memberships")
    .withIndex("by_user_channel", (q) =>
      q.eq("userId", ctx.user._id).eq("channelId", channelId)
    )
    .unique()

  if (!membership) {
    throw new ConvexError("Not a member of this channel")
  }

  return ctx.db.insert("messages", {
    channelId,
    body,
    authorId: ctx.user._id,
  })
}

// NOTE: Since convex v1.31.0, always pass the table name as the first
// argument to ctx.db.get(), ctx.db.patch(), ctx.db.replace(), and
// ctx.db.delete(). This is more secure and will be required in the future.
// Example: ctx.db.get("messages", id) instead of ctx.db.get(id)
```

## Step 3: Create Thin Endpoint

```typescript
// convex/messages.ts
import { query, mutation } from "./functions"
import { v } from "convex/values"
import { getMessageWithAuthor, sendMessage } from "./model/messages"

export const get = query({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    return getMessageWithAuthor(ctx, id)
  },
})

export const send = mutation({
  args: {
    channelId: v.id("channels"),
    body: v.string(),
  },
  handler: async (ctx, args) => {
    return sendMessage(ctx, args)
  },
})
```

## Step 4: Add Argument Validators

Always validate arguments on public functions:

```typescript
// Reuse validators from schema
import schema from "./schema";
const { channelId, body } = schema.tables.messages.validator.fields;

export const send = mutation({
  args: { channelId, body },
  handler: async (ctx, args) => { ... },
});

// Or define inline
export const search = query({
  args: {
    query: v.string(),
    limit: v.optional(v.number()),
  },
  handler: async (ctx, { query, limit = 20 }) => { ... },
});
```

## Step 5: Handle Common Patterns

### List with Pagination

```typescript
import { paginationOptsValidator } from "convex/server"

export const list = query({
  args: {
    channelId: v.id("channels"),
    paginationOpts: paginationOptsValidator,
  },
  handler: async (ctx, { channelId, paginationOpts }) => {
    return ctx.db
      .query("messages")
      .withIndex("by_channel", (q) => q.eq("channelId", channelId))
      .order("desc")
      .paginate(paginationOpts)
  },
})
```

### Get or Throw

```typescript
export const get = query({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    const message = await ctx.db.get("messages", id)
    if (!message) throw new ConvexError("Message not found")
    return message
  },
})
```

### Current User Scope

```typescript
export const listMy = query({
  args: {},
  handler: async (ctx) => {
    if (!ctx.user) return []
    return ctx.db
      .query("messages")
      .withIndex("by_author", (q) => q.eq("authorId", ctx.user._id))
      .collect()
  },
})
```

### Create with Validation

```typescript
export const create = mutation({
  args: {
    channelId: v.id("channels"),
    body: v.string(),
  },
  handler: async (ctx, { channelId, body }) => {
    // Validate
    if (body.trim().length === 0) {
      throw new ConvexError("Message cannot be empty")
    }

    // Create
    return ctx.db.insert("messages", {
      channelId,
      body: body.trim(),
      authorId: ctx.user._id,
    })
  },
})
```

### Update with Ownership Check

```typescript
export const update = mutation({
  args: {
    id: v.id("messages"),
    body: v.string(),
  },
  handler: async (ctx, { id, body }) => {
    const message = await ctx.db.get("messages", id)
    if (!message) throw new ConvexError("Message not found")
    if (message.authorId !== ctx.user._id) {
      throw new ConvexError("Can only edit your own messages")
    }

    await ctx.db.patch("messages", id, {
      body,
      editedAt: Date.now(),
    })
  },
})
```

### Delete with Authorization

```typescript
export const remove = mutation({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    const message = await ctx.db.get("messages", id)
    if (!message) throw new ConvexError("Message not found")

    const isOwner = message.authorId === ctx.user._id
    const isAdmin = ctx.user.role === "admin"

    if (!isOwner && !isAdmin) {
      throw new ConvexError("Not authorized to delete this message")
    }

    await ctx.db.delete("messages", id)
  },
})
```

## Step 6: Verify

```bash
npx convex dev
```

Check:

- TypeScript compiles without errors
- Functions appear in dashboard
- Test functions work correctly

</process>

<anti_patterns>
**Avoid:**

- Using arrow function syntax
- Missing argument validators
- Putting all logic in handlers
- Using `ctx.runQuery` inside queries
- Importing from `_generated/server` directly (use custom builders)
  </anti_patterns>

<success_criteria>
Functions are well-written when:

- [ ] Using object syntax with args
- [ ] All public functions have argument validators
- [ ] Complex logic extracted to helpers
- [ ] Proper authorization checks
- [ ] Using indexes for database queries
- [ ] Error handling with ConvexError
- [ ] Following naming conventions
      </success_criteria>
