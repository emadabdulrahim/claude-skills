<overview>
Common mistakes and anti-patterns to avoid when building Convex applications. Each anti-pattern includes what's wrong and the correct approach.
</overview>

<database_anti_patterns>
<full_table_scan>
**Anti-pattern: Scanning entire tables**

```typescript
// BAD - reads ALL messages, filters in memory
const messages = await ctx.db.query("messages").collect()
const channelMessages = messages.filter((m) => m.channelId === channelId)

// GOOD - use index to read only what's needed
const channelMessages = await ctx.db
  .query("messages")
  .withIndex("by_channel", (q) => q.eq("channelId", channelId))
  .collect()
```

**Why it's bad:** Reads every document in the table, consumes bandwidth, slow on large tables, may hit transaction limits.
</full_table_scan>

<unbounded_collect>
**Anti-pattern: Collecting without limits**

```typescript
// BAD - could return millions of documents
const allUsers = await ctx.db.query("users").collect()

// BAD - filter doesn't limit the scan
const activeUsers = await ctx.db
  .query("users")
  .filter((q) => q.eq(q.field("status"), "active"))
  .collect()

// GOOD - use take() or pagination
const recentUsers = await ctx.db.query("users").order("desc").take(100)

// GOOD - use index + take
const activeUsers = await ctx.db
  .query("users")
  .withIndex("by_status", (q) => q.eq("status", "active"))
  .take(100)
```

**Why it's bad:** Can OOM, timeout, or hit transaction limits on large tables.
</unbounded_collect>

<redundant_indexes>
**Anti-pattern: Creating redundant indexes**

```typescript
// BAD - by_channel is subset of by_channel_user
defineTable({ ... })
  .index("by_channel", ["channelId"])
  .index("by_channel_user", ["channelId", "userId"])

// GOOD - one index serves both patterns
defineTable({ ... })
  .index("by_channel_user", ["channelId", "userId"])

// Query by channel only:
.withIndex("by_channel_user", q => q.eq("channelId", id))
```

**Why it's bad:** Wastes storage, increases write overhead, no benefit.
</redundant_indexes>

<filter_over_index>
**Anti-pattern: Using .filter() when index would work**

```typescript
// BAD - filter runs after fetching
const results = await ctx.db
  .query("messages")
  .filter((q) => q.eq(q.field("authorId"), userId))
  .collect()

// GOOD - index filters at database level
const results = await ctx.db
  .query("messages")
  .withIndex("by_author", (q) => q.eq("authorId", userId))
  .collect()
```

**Why it's bad:** Filter reads all documents, then discards non-matches. Index only reads matches.
</filter_over_index>
</database_anti_patterns>

<function_anti_patterns>
<arrow_function_syntax>
**Anti-pattern: Using arrow function syntax**

```typescript
// BAD - old syntax, can't have args validators
export const list = query(async (ctx) => {
  return ctx.db.query("messages").collect()
})

// GOOD - object syntax with validators
export const list = query({
  args: {},
  handler: async (ctx) => {
    return ctx.db.query("messages").collect()
  },
})
```

**Why it's bad:** Can't add argument validators, harder to add returns validator, not the supported pattern.
</arrow_function_syntax>

<no_argument_validators>
**Anti-pattern: Missing argument validators**

```typescript
// BAD - accepts any arguments
export const updateUser = mutation({
  handler: async (ctx, args) => {
    await ctx.db.patch("users", args.id, args.data)
  },
})

// GOOD - validates all arguments
export const updateUser = mutation({
  args: {
    id: v.id("users"),
    data: v.object({
      name: v.optional(v.string()),
      bio: v.optional(v.string()),
    }),
  },
  handler: async (ctx, { id, data }) => {
    await ctx.db.patch("users", id, data)
  },
})
```

**Why it's bad:** Security vulnerability - clients can pass malicious data.
</no_argument_validators>

<floating_promises>
**Anti-pattern: Not awaiting promises**

```typescript
// BAD - promises float, errors lost
export const send = mutation({
  handler: async (ctx, args) => {
    ctx.db.insert("messages", args) // Not awaited!
    ctx.scheduler.runAfter(0, internal.foo) // Not awaited!
  },
})

// GOOD - await all promises
export const send = mutation({
  handler: async (ctx, args) => {
    await ctx.db.insert("messages", args)
    await ctx.scheduler.runAfter(0, internal.foo)
  },
})
```

**Why it's bad:** Operations may not complete, errors are silently swallowed.
</floating_promises>

<run_query_in_query>
**Prefer direct `ctx.db` over `ctx.runQuery/runMutation` inside queries/mutations**

`ctx.runQuery` and `ctx.runMutation` are officially supported inside queries and mutations (they run within the same transaction). However, they incur overhead from argument/return validation and creating an isolated JS context. Prefer direct `ctx.db` when the data is readily available.

```typescript
// SLOWER - extra overhead from validation + isolated JS context
export const getWithAuthor = query({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    const message = await ctx.db.get("messages", id)
    const author = await ctx.runQuery(api.users.get, { id: message.authorId })
    return { ...message, author }
  },
})

// FASTER - direct database access, no extra overhead
export const getWithAuthor = query({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    const message = await ctx.db.get("messages", id)
    const author = await ctx.db.get("users", message.authorId)
    return { ...message, author }
  },
})
```

**Why direct db is better here:** Extra function call overhead from validation and isolated JS context creation.

**When `runQuery`/`runMutation` is appropriate:** Reusing existing query logic for composability, calling internal functions with complex business logic, or when the overhead is negligible relative to the overall function cost.
</run_query_in_query>

<action_for_everything>
**Anti-pattern: Using actions for non-external operations**

```typescript
// BAD - action for pure computation
export const formatText = action({
  args: { text: v.string() },
  handler: async (ctx, { text }) => {
    return text.trim().toUpperCase()
  },
})

// GOOD - plain function
function formatText(text: string): string {
  return text.trim().toUpperCase()
}

// Actions are for external APIs only
export const sendEmail = action({
  args: { to: v.string(), body: v.string() },
  handler: async (ctx, { to, body }) => {
    await resend.emails.send({ to, html: body })
  },
})
```

**Why it's bad:** Actions have overhead, can't access db directly, no automatic retries.
</action_for_everything>

<direct_action_calls>
**Anti-pattern: Calling actions directly from clients**

```typescript
// BAD - action called directly
// Client: await sendPayment({ orderId, amount })

// GOOD - mutation records intent, schedules action
export const startPayment = mutation({
  args: { orderId: v.id("orders") },
  handler: async (ctx, { orderId }) => {
    await ctx.db.patch("orders", orderId, { status: "processing" })
    await ctx.scheduler.runAfter(0, internal.payments.process, { orderId })
  },
})
```

**Why it's bad:** No record of intent if action fails, harder to retry, no transactional guarantees.
</direct_action_calls>
</function_anti_patterns>

<auth_anti_patterns>
<no_auth_check>
**Anti-pattern: No authentication check**

```typescript
// BAD - anyone can call this
export const deleteMessage = mutation({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    await ctx.db.delete("messages", id)
  },
})

// GOOD - verify authentication
export const deleteMessage = mutation({
  args: { id: v.id("messages") },
  handler: async (ctx, { id }) => {
    const identity = await ctx.auth.getUserIdentity()
    if (!identity) throw new ConvexError("Must be logged in")

    const message = await ctx.db.get("messages", id)
    if (message?.authorId !== identity.subject) {
      throw new ConvexError("Not authorized")
    }

    await ctx.db.delete("messages", id)
  },
})
```

**Why it's bad:** Public endpoint with no access control - security vulnerability.
</no_auth_check>

<trusting_client_ids>
**Anti-pattern: Trusting client-provided user IDs**

```typescript
// BAD - client provides userId
export const getUserData = query({
  args: { userId: v.id("users") },
  handler: async (ctx, { userId }) => {
    return ctx.db.get("users", userId) // Returns any user's data!
  },
})

// GOOD - use authenticated user
export const getMyData = query({
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity()
    if (!identity) return null
    return ctx.db
      .query("users")
      .withIndex("by_token", (q) => q.eq("tokenId", identity.subject))
      .unique()
  },
})
```

**Why it's bad:** Attacker can request any user's data by providing their ID.
</trusting_client_ids>

<spoofable_identifiers>
**Anti-pattern: Using email/username for authorization**

```typescript
// BAD - email can be guessed/enumerated
export const isAdmin = query({
  args: { email: v.string() },
  handler: async (ctx, { email }) => {
    const user = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", email))
      .unique()
    return user?.role === "admin"
  },
})

// GOOD - use unforgeable authenticated identity
export const isAdmin = query({
  handler: async (ctx) => {
    if (!ctx.user) return false
    return ctx.user.role === "admin"
  },
})
```

**Why it's bad:** Emails can be guessed, spoofed, or enumerated.
</spoofable_identifiers>
</auth_anti_patterns>

<type_anti_patterns>
<duplicate_types>
**Anti-pattern: Hand-rolling types that duplicate validators**

```typescript
// BAD - type and validator can diverge
type User = {
  name: string;
  email: string;
  age: number;
};

export const createUser = mutation({
  args: {
    name: v.string(),
    email: v.string(),
    age: v.number(),
  },
  handler: async (ctx, args) => { ... },
});

// GOOD - derive types from validators
const userArgs = {
  name: v.string(),
  email: v.string(),
  age: v.number(),
};

type UserArgs = Infer<typeof v.object(userArgs)>;

export const createUser = mutation({
  args: userArgs,
  handler: async (ctx, args: UserArgs) => { ... },
});
```

**Why it's bad:** Types and validators can get out of sync, causing runtime errors.
</duplicate_types>

<importing_raw_builders>
**Anti-pattern: Importing raw query/mutation from \_generated**

```typescript
// BAD - bypasses custom auth logic
import { query, mutation } from "./_generated/server"

// GOOD - use custom builders
import { query, mutation } from "./functions"
```

**Why it's bad:** Bypasses authentication, RLS, and other cross-cutting concerns.
</importing_raw_builders>

<any_types>
**Anti-pattern: Using any instead of generated types**

```typescript
// BAD - loses type safety
export const update = mutation({
  handler: async (ctx, args: any) => {
    await ctx.db.patch("users", args.id, args.data)
  },
})

// GOOD - use generated types
import { Doc, Id } from "./_generated/dataModel"

export const update = mutation({
  args: {
    id: v.id("users"),
    data: v.object({ name: v.optional(v.string()) }),
  },
  handler: async (ctx, { id, data }) => {
    await ctx.db.patch("users", id, data)
  },
})
```

**Why it's bad:** Loses all type checking, errors only caught at runtime.
</any_types>
</type_anti_patterns>

<organization_anti_patterns>
<logic_in_endpoints>
**Anti-pattern: All logic in endpoint handlers**

```typescript
// BAD - large handler with mixed concerns
export const sendMessage = mutation({
  args: { channelId: v.id("channels"), body: v.string() },
  handler: async (ctx, { channelId, body }) => {
    // 50 lines of validation
    // 30 lines of business logic
    // 20 lines of side effects
  },
})

// GOOD - delegate to helpers
export const sendMessage = mutation({
  args: { channelId: v.id("channels"), body: v.string() },
  handler: async (ctx, args) => {
    return sendMessageLogic(ctx, args)
  },
})

// model/messages.ts
export async function sendMessageLogic(ctx, args) {
  await validateMessage(ctx, args)
  const id = await createMessage(ctx, args)
  await notifyMembers(ctx, args.channelId)
  return id
}
```

**Why it's bad:** Hard to test, hard to reuse, hard to understand.
</logic_in_endpoints>

<scattered_validators>
**Anti-pattern: Defining validators in multiple places**

```typescript
// BAD - same fields defined in multiple files
// users.ts
args: { name: v.string(), email: v.string(), role: v.string() }

// admin.ts
args: { name: v.string(), email: v.string(), role: v.string() }

// GOOD - define once in schema, import everywhere
// schema.ts
export const userFields = {
  name: v.string(),
  email: v.string(),
  role: v.union(v.literal("admin"), v.literal("user")),
};

// users.ts
import { userFields } from "./schema";
args: pick(userFields, ["name", "email"])
```

**Why it's bad:** Fields can diverge, changes need updating in multiple places.
</scattered_validators>
</organization_anti_patterns>
