<overview>
Convex functions are serverless TypeScript functions that run in the Convex runtime. There are three types: queries (read data), mutations (write data), and actions (external APIs). All functions are automatically exposed as APIs.
</overview>

<function_types>
| Type | Database | Transactional | Cached | Realtime | External APIs |
|------|----------|---------------|--------|----------|---------------|
| Query | Read | Yes | Yes | Yes | No |
| Mutation | Read/Write | Yes | No | No | No |
| Action | No (use runQuery/runMutation) | No | No | No | Yes |
</function_types>

<queries>
<query_basics>
Queries read data and are automatically cached and reactive:

```typescript
import { query } from "./_generated/server"
import { v } from "convex/values"

export const list = query({
  args: { channelId: v.id("channels") },
  handler: async (ctx, { channelId }) => {
    return ctx.db
      .query("messages")
      .withIndex("by_channel", (q) => q.eq("channelId", channelId))
      .order("desc")
      .take(50)
  },
})
```

**Key characteristics:**

- Deterministic - same inputs always produce same outputs
- Cached - results cached and invalidated on data changes
- Reactive - clients auto-update when data changes
- Fast - should complete in <100ms, touch <few hundred docs
  </query_basics>

<query_methods>

```typescript
// Get by ID (table-name-first is preferred for clarity)
const doc = await ctx.db.get("messages", id);

// Query with index
const results = await ctx.db
  .query("messages")
  .withIndex("by_channel", q => q.eq("channelId", id))
  .collect();

// Ordering
.order("asc")  // oldest first (default)
.order("desc") // newest first

// Limiting results
.first()       // First result or null
.unique()      // Exactly one result or throws
.take(n)       // First n results
.collect()     // All results (use sparingly)

// Pagination
.paginate(paginationOpts)
```

</query_methods>
</queries>

<mutations>
<mutation_basics>
Mutations write data and run as transactions:

```typescript
import { mutation } from "./_generated/server"
import { v } from "convex/values"

export const send = mutation({
  args: {
    channelId: v.id("channels"),
    body: v.string(),
  },
  handler: async (ctx, { channelId, body }) => {
    const user = await ctx.auth.getUserIdentity()
    if (!user) throw new Error("Not authenticated")

    return ctx.db.insert("messages", {
      channelId,
      body,
      authorId: user.subject,
    })
  },
})
```

**Key characteristics:**

- Atomic - all changes commit together or none do
- Isolated - no partial states visible to other transactions
- Cannot call external APIs
- Should be fast (<few hundred docs)
  </mutation_basics>

<mutation_operations>

```typescript
// Insert - returns new document ID
const id = await ctx.db.insert("messages", { body: "Hello" })

// Patch - shallow merge, update specific fields (table-name-first preferred)
await ctx.db.patch("messages", id, { body: "Updated" })

// Replace - replace entire document (except system fields)
await ctx.db.replace("messages", id, { body: "Replaced", newField: true })

// Delete
await ctx.db.delete("messages", id)
```

</mutation_operations>
</mutations>

<actions>
<action_basics>
Actions can call external APIs but cannot directly access the database:

```typescript
import { action } from "./_generated/server"
import { internal } from "./_generated/api"
import { v } from "convex/values"

export const processPayment = action({
  args: { orderId: v.id("orders"), amount: v.number() },
  handler: async (ctx, { orderId, amount }) => {
    // Call external API
    const result = await stripe.charges.create({ amount })

    // Update database via mutation
    await ctx.runMutation(internal.orders.markPaid, {
      orderId,
      chargeId: result.id,
    })

    return result
  },
})
```

**Key characteristics:**

- Can call any external API (Stripe, OpenAI, etc.)
- Not transactional
- Use `ctx.runQuery()` and `ctx.runMutation()` for database access
- Run at most once (no automatic retries)
  </action_basics>

<node_actions>
For Node.js-specific packages, add `"use node"` directive:

```typescript
"use node"

import { action } from "./_generated/server"
import SomeNodePackage from "some-node-package"

export const doSomething = action({
  args: {},
  handler: async (ctx, args) => {
    // Can use Node.js APIs and packages
  },
})
```

Files with `"use node"` can only contain actions, not queries or mutations.
</node_actions>

<action_pattern>
**Recommended pattern**: Don't call actions directly from clients. Instead:

```typescript
// Client calls mutation
export const startPayment = mutation({
  args: { orderId: v.id("orders") },
  handler: async (ctx, { orderId }) => {
    // Record intent in database
    await ctx.db.patch("orders", orderId, { status: "processing" })

    // Schedule action
    await ctx.scheduler.runAfter(0, internal.payments.process, { orderId })
  },
})

// Action runs async
export const process = internalAction({
  args: { orderId: v.id("orders") },
  handler: async (ctx, { orderId }) => {
    // External API call
    // Update via mutation
  },
})
```

</action_pattern>
</actions>

<internal_functions>
Internal functions can only be called from other Convex functions, not clients:

```typescript
import {
  internalQuery,
  internalMutation,
  internalAction,
} from "./_generated/server"
import { internal } from "./_generated/api"

export const getSecretData = internalQuery({
  args: { userId: v.id("users") },
  handler: async (ctx, { userId }) => {
    // Only callable from other functions
  },
})

// Call from another function
const data = await ctx.runQuery(internal.secrets.getSecretData, { userId })
```

**Use internal functions for:**

- Sensitive operations that shouldn't be client-callable
- Helper functions called by schedulers
- Operations triggered by webhooks
  </internal_functions>

<argument_validation>
<validation_basics>
Always define argument validators for public functions:

```typescript
export const updateMessage = mutation({
  args: {
    id: v.id("messages"), // Validates it's a messages table ID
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

</validation_basics>

<return_validators>
Optionally validate return types:

```typescript
export const get = query({
  args: { id: v.id("users") },
  returns: v.union(
    v.object({
      _id: v.id("users"),
      name: v.string(),
      email: v.string(),
    }),
    v.null()
  ),
  handler: async (ctx, { id }) => {
    return ctx.db.get("users", id)
  },
})
```

Note: For nullable returns, you can use either `v.union(v.object({...}), v.null())` or `v.nullable(v.object({...}))` -- they are equivalent.
</return_validators>
</argument_validation>

<function_context>
<context_properties>

**QueryCtx** (available in queries):
| Property | Type | Description |
|----------|------|-------------|
| `db` | `DatabaseReader` | Read-only database access |
| `auth` | `Auth` | Authentication info |
| `storage` | `StorageReader` | Read-only file storage |
| `runQuery` | `(query, args) => Promise` | Call another query (same transaction, has overhead) |

**MutationCtx** (available in mutations):
| Property | Type | Description |
|----------|------|-------------|
| `db` | `DatabaseWriter` | Read/write database access |
| `auth` | `Auth` | Authentication info |
| `storage` | `StorageWriter` | Read/write file storage |
| `scheduler` | `Scheduler` | Schedule future function runs |
| `runQuery` | `(query, args) => Promise` | Call a query (same transaction, has overhead) |
| `runMutation` | `(mutation, args) => Promise` | Call a mutation (sub-transaction, has overhead) |

**ActionCtx** (available in actions):
| Property | Type | Description |
|----------|------|-------------|
| `auth` | `Auth` | Authentication info |
| `storage` | `StorageActionWriter` | Read/write file storage |
| `scheduler` | `Scheduler` | Schedule future function runs |
| `runQuery` | `(query, args) => Promise` | Call a query |
| `runMutation` | `(mutation, args) => Promise` | Call a mutation |
| `runAction` | `(action, args) => Promise` | Call another action |
| `vectorSearch` | `(table, index, query) => Promise` | Run vector search |

```typescript
handler: async (ctx, args) => {
  // Database access (queries and mutations only)
  ctx.db.get("table", id)
  ctx.db.query("table")
  ctx.db.insert("table", doc)
  ctx.db.patch("table", id, updates)
  ctx.db.replace("table", id, newDoc)
  ctx.db.delete("table", id)

  // Authentication
  const identity = await ctx.auth.getUserIdentity()

  // Storage (mutations and actions)
  ctx.storage.getUrl(storageId)
  ctx.storage.store(blob)

  // Scheduling (mutations and actions)
  ctx.scheduler.runAfter(delayMs, functionRef, args)
  ctx.scheduler.runAt(timestamp, functionRef, args)

  // Call other functions (actions: required for db access; queries/mutations: supported but has overhead)
  ctx.runQuery(queryRef, args)
  ctx.runMutation(mutationRef, args)
  ctx.runAction(actionRef, args) // actions only
}
```

</context_properties>
</function_context>

<anti_patterns>
**DON'T:**

- Use arrow function syntax: `query(async () => {})` - always use object syntax
- Skip argument validators on public functions
- Prefer `ctx.runQuery/runMutation` inside queries/mutations when direct `ctx.db` would work (extra overhead from validation and isolated JS context)
- Use actions for things that could be queries/mutations
- Make queries/mutations that touch thousands of documents

**DO:**

- Always use `query({ args, handler })` object syntax
- Validate all public function arguments
- Keep functions fast (<100ms target)
- Use indexes for all database queries
- Extract shared logic into TypeScript helpers
  </anti_patterns>
