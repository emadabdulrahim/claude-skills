<overview>
Best practices for building production-quality Convex applications covering security, performance, code organization, and development workflow.
</overview>

<security>
<argument_validation>
Always validate arguments on public functions:

```typescript
// BAD - no validation, accepts anything
export const updateMessage = mutation({
  handler: async (ctx, { id, update }) => {
    await ctx.db.patch("messages", id, update) // Could update ANY fields
  },
})

// GOOD - validates table and fields
export const updateMessage = mutation({
  args: {
    id: v.id("messages"), // Must be messages table
    update: v.object({
      body: v.optional(v.string()),
      edited: v.optional(v.boolean()),
    }),
  },
  handler: async (ctx, { id, update }) => {
    await ctx.db.patch("messages", id, update)
  },
})
```

</argument_validation>

<authentication_checks>
Check authentication in every public function:

```typescript
// Use custom builders that enforce auth
export const authenticatedMutation = customMutation(baseMutation, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    if (!user) throw new ConvexError("Authentication required")
    return { ctx: { ...ctx, user }, args: {} }
  },
})

// Or check manually
export const sendMessage = mutation({
  args: { channelId: v.id("channels"), body: v.string() },
  handler: async (ctx, args) => {
    const identity = await ctx.auth.getUserIdentity()
    if (!identity) throw new ConvexError("Must be logged in")
    // ...
  },
})
```

</authentication_checks>

<authorization_checks>
Verify user has permission for the action:

```typescript
export const deleteMessage = mutation({
  args: { messageId: v.id("messages") },
  handler: async (ctx, { messageId }) => {
    const message = await ctx.db.get("messages", messageId)
    if (!message) throw new ConvexError("Message not found")

    // Check ownership OR admin role
    const isOwner = message.authorId === ctx.user._id
    const isAdmin = ctx.user.role === "admin"

    if (!isOwner && !isAdmin) {
      throw new ConvexError("You cannot delete this message")
    }

    await ctx.db.delete("messages", messageId)
  },
})
```

</authorization_checks>

<internal_functions>
Use internal functions for sensitive operations:

```typescript
// Public mutation schedules internal action
export const startPayment = mutation({
  args: { orderId: v.id("orders") },
  handler: async (ctx, { orderId }) => {
    // Validate user owns order
    const order = await ctx.db.get("orders", orderId)
    if (order?.userId !== ctx.user._id) {
      throw new ConvexError("Order not found")
    }

    // Schedule internal action (can't be called directly by client)
    await ctx.scheduler.runAfter(0, internal.payments.process, { orderId })
  },
})

// Internal action does actual work
export const process = internalAction({
  args: { orderId: v.id("orders") },
  handler: async (ctx, { orderId }) => {
    // Safe to process - only called from trusted code
  },
})
```

</internal_functions>

<id_validation>
Use unforgeable IDs, not user-provided identifiers:

```typescript
// BAD - email can be spoofed
export const getUserData = query({
  args: { email: v.string() },
  handler: async (ctx, { email }) => {
    // Attacker can query any user's data
  },
})

// GOOD - use authenticated user's ID
export const getMyData = query({
  handler: async (ctx) => {
    return ctx.db.get("users", ctx.user._id)
  },
})

// GOOD - validate ownership
export const getMessage = query({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    const message = await ctx.db.get("messages", id)
    if (message?.authorId !== ctx.user._id) return null
    return message
  },
})
```

</id_validation>
</security>

<performance>
<use_indexes>
Always use indexes for queries on large tables:

```typescript
// BAD - scans entire table
const results = await ctx.db.query("messages").collect()
const filtered = results.filter((m) => m.channelId === channelId)

// GOOD - uses index
const results = await ctx.db
  .query("messages")
  .withIndex("by_channel", (q) => q.eq("channelId", channelId))
  .collect()
```

</use_indexes>

<limit_results>
Don't collect unbounded result sets:

```typescript
// BAD - could return millions of rows
const allMessages = await ctx.db.query("messages").collect()

// GOOD - limit results
const recentMessages = await ctx.db
  .query("messages")
  .withIndex("by_channel", (q) => q.eq("channelId", channelId))
  .order("desc")
  .take(100)

// GOOD - use pagination
const page = await ctx.db
  .query("messages")
  .withIndex("by_channel", (q) => q.eq("channelId", channelId))
  .paginate(paginationOpts)
```

</limit_results>

<avoid_redundant_indexes>
One compound index can serve multiple query patterns:

```typescript
// BAD - redundant indexes
.index("by_channel", ["channelId"])
.index("by_channel_user", ["channelId", "userId"])

// GOOD - use compound index for both patterns
.index("by_channel_user", ["channelId", "userId"])

// Query by channel only (partial match)
.withIndex("by_channel_user", q => q.eq("channelId", id))

// Query by channel AND user
.withIndex("by_channel_user", q => q.eq("channelId", id).eq("userId", uid))
```

</avoid_redundant_indexes>

<prefer_direct_db_access>
Prefer direct `ctx.db` over `ctx.runQuery/runMutation` in queries/mutations when possible:

`ctx.runQuery` and `ctx.runMutation` are officially supported inside queries and mutations (they run within the same transaction). However, they incur overhead from argument/return validation and creating an isolated JS context. Direct `ctx.db` access is faster and simpler for most cases.

```typescript
// SLOWER - extra overhead from validation + isolated JS context
export const getMessageWithAuthor = query({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    const message = await ctx.db.get("messages", id)
    const author = await ctx.runQuery(api.users.get, { id: message.authorId })
    return { ...message, author }
  },
})

// FASTER - direct database access, no extra overhead
export const getMessageWithAuthor = query({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    const message = await ctx.db.get("messages", id)
    const author = await ctx.db.get("users", message.authorId)
    return { ...message, author }
  },
})
```

**When `runQuery`/`runMutation` is appropriate inside queries/mutations:**

- Reusing an existing query's logic without duplicating code (composability)
- Calling an internal function that encapsulates complex business logic
- When the overhead is negligible relative to the overall function cost

**When to prefer direct `ctx.db` instead:**

- Simple lookups (e.g., `ctx.db.get` instead of `ctx.runQuery`)
- Performance-critical paths where every millisecond matters
- When you'd just be wrapping a single `ctx.db` call

</prefer_direct_db_access>

<plain_functions_over_actions>
Use plain TypeScript instead of actions when possible:

```typescript
// BAD - unnecessary action overhead
export const formatMessage = action({
  args: { text: v.string() },
  handler: async (ctx, { text }) => {
    return text.trim().toLowerCase() // No external API needed
  },
})

// GOOD - plain function
function formatMessage(text: string): string {
  return text.trim().toLowerCase()
}

// Only use actions for external APIs
export const sendEmail = action({
  args: { to: v.string(), body: v.string() },
  handler: async (ctx, { to, body }) => {
    await resend.emails.send({ to, html: body }) // External API
  },
})
```

</plain_functions_over_actions>
</performance>

<code_organization>
<thin_endpoints>
Keep endpoint handlers minimal, delegate to helpers:

```typescript
// model/messages.ts
export async function sendMessage(
  ctx: MutationCtx & { user: Doc<"users"> },
  { channelId, body }: { channelId: Id<"channels">; body: string }
) {
  await verifyChannelMembership(ctx, channelId)
  const messageId = await ctx.db.insert("messages", {
    channelId,
    body,
    authorId: ctx.user._id,
  })
  await notifyChannelMembers(ctx, channelId, messageId)
  return messageId
}

// messages.ts
export const send = mutation({
  args: { channelId: v.id("channels"), body: v.string() },
  handler: async (ctx, args) => {
    return sendMessage(ctx, args) // Thin wrapper
  },
})
```

</thin_endpoints>

<single_import_source>
Import custom builders from one place:

```typescript
// functions.ts
export { query, mutation, action, authenticatedMutation, adminQuery }

// All other files
import { query, mutation } from "./functions" // NOT from _generated
```

</single_import_source>

<shared_validators>
Define validators once, reuse everywhere:

```typescript
// schema.ts
export const messageFields = {
  channelId: v.id("channels"),
  body: v.string(),
  authorId: v.id("users"),
};

// functions
import { messageFields } from "./schema";
const { channelId, body } = messageFields;

export const send = mutation({
  args: { channelId, body },
  handler: async (ctx, args) => { ... },
});
```

</shared_validators>
</code_organization>

<development_workflow>
<await_promises>
Always await promises:

```typescript
// BAD - promise floats, errors silently lost
export const send = mutation({
  handler: async (ctx, args) => {
    ctx.db.insert("messages", args) // Not awaited!
    ctx.scheduler.runAfter(0, internal.notify, args) // Not awaited!
  },
})

// GOOD - all promises awaited
export const send = mutation({
  handler: async (ctx, args) => {
    await ctx.db.insert("messages", args)
    await ctx.scheduler.runAfter(0, internal.notify, args)
  },
})
```

Enable ESLint rule: `@typescript-eslint/no-floating-promises`
</await_promises>

<use_object_syntax>
Always use object syntax for functions:

```typescript
// BAD - old arrow syntax
export const list = query(async (ctx) => {
  return ctx.db.query("messages").collect()
})

// GOOD - object syntax with args
export const list = query({
  args: {},
  handler: async (ctx) => {
    return ctx.db.query("messages").collect()
  },
})
```

</use_object_syntax>

<test_locally>
Test functions locally before deploying:

```bash
# Run local dev server
npx convex dev

# Test in dashboard
# https://dashboard.convex.dev

# Run automated tests
npm test  # with convex-test
```

</test_locally>
</development_workflow>

<convex_helpers_usage>
Leverage convex-helpers for common patterns:

```typescript
// Custom function builders
import {
  customQuery,
  customMutation,
} from "convex-helpers/server/customFunctions"

// Relationships
import {
  getManyFrom,
  getOneFromOrThrow,
} from "convex-helpers/server/relationships"

// Filtering
import { filter } from "convex-helpers/server/filter"

// Validators
import { partial, literals, brandedString } from "convex-helpers/validators"

// Row-level security
import { wrapDatabaseReader } from "convex-helpers/server/rowLevelSecurity"

// Triggers
import { Triggers } from "convex-helpers/server/triggers"
```

</convex_helpers_usage>
