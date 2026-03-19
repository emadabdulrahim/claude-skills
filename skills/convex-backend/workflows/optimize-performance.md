# Workflow: Optimize Performance

<required_reading>
**Read these reference files NOW:**

1. references/best-practices.md
2. references/schema-design.md
3. references/anti-patterns.md
   </required_reading>

<process>
## Step 1: Identify Slow Functions

Check dashboard Logs for:

- Functions taking >100ms
- Functions reading many documents
- Frequent function calls

## Step 2: Add Missing Indexes

### Find queries without indexes:

```typescript
// SLOW - full table scan
const items = await ctx.db
  .query("items")
  .filter((q) => q.eq(q.field("status"), "active"))
  .collect()

// FAST - uses index
const items = await ctx.db
  .query("items")
  .withIndex("by_status", (q) => q.eq("status", "active"))
  .collect()
```

### Add index to schema:

```typescript
items: defineTable({ ... })
  .index("by_status", ["status"]),
```

### Use compound indexes efficiently:

```typescript
// One index serves multiple query patterns
.index("by_user_status", ["userId", "status"])

// Query by user only (prefix match)
.withIndex("by_user_status", q => q.eq("userId", userId))

// Query by user AND status
.withIndex("by_user_status", q => q.eq("userId", userId).eq("status", "active"))
```

## Step 3: Limit Result Sets

### Use .take() instead of .collect():

```typescript
// BAD - fetches everything
const all = await ctx.db.query("messages").collect()

// GOOD - fetches only what's needed
const recent = await ctx.db
  .query("messages")
  .withIndex("by_channel", (q) => q.eq("channelId", id))
  .order("desc")
  .take(50)
```

### Use pagination for large lists:

```typescript
export const list = query({
  args: { paginationOpts: paginationOptsValidator },
  handler: async (ctx, { paginationOpts }) => {
    return ctx.db.query("items").order("desc").paginate(paginationOpts)
  },
})
```

## Step 4: Denormalize Hot Data

For frequently accessed computed data:

```typescript
// Instead of counting on every query
const count = await ctx.db.query("messages")
  .withIndex("by_channel", q => q.eq("channelId", id))
  .collect()
  .length;

// Store count in parent document
channels: defineTable({
  name: v.string(),
  messageCount: v.number(),  // Denormalized count
}),

// Update count when messages change
export const send = mutation({
  handler: async (ctx, { channelId, body }) => {
    await ctx.db.insert("messages", { channelId, body, authorId: ctx.user._id });

    // Update denormalized count
    const channel = await ctx.db.get(channelId);
    await ctx.db.patch(channelId, { messageCount: (channel?.messageCount ?? 0) + 1 });
  },
});
```

## Step 5: Use Efficient Patterns

### Batch reads:

```typescript
// BAD - N+1 queries
const messages = await ctx.db.query("messages").take(50)
for (const msg of messages) {
  const author = await ctx.db.get(msg.authorId) // 50 separate reads!
}

// GOOD - batch with asyncMap
import { asyncMap } from "convex-helpers"

const messages = await ctx.db.query("messages").take(50)
const authorIds = [...new Set(messages.map((m) => m.authorId))]
const authors = await asyncMap(authorIds, (id) => ctx.db.get(id))
const authorMap = Object.fromEntries(authors.map((a) => [a._id, a]))

const messagesWithAuthors = messages.map((m) => ({
  ...m,
  author: authorMap[m.authorId],
}))
```

### Avoid runQuery/runMutation in queries:

```typescript
// BAD - overhead for each call
const getWithAuthor = query({
  handler: async (ctx, { id }) => {
    const message = await ctx.db.get(id)
    const author = await ctx.runQuery(api.users.get, { id: message.authorId })
    return { ...message, author }
  },
})

// GOOD - direct db access
const getWithAuthor = query({
  handler: async (ctx, { id }) => {
    const message = await ctx.db.get(id)
    const author = await ctx.db.get(message.authorId)
    return { ...message, author }
  },
})
```

## Step 6: Optimize Actions

### Use plain functions when possible:

```typescript
// BAD - action overhead for simple computation
export const format = action({
  handler: async (ctx, { text }) => text.toUpperCase(),
})

// GOOD - plain function
function format(text: string) {
  return text.toUpperCase()
}
```

### Avoid actions when mutation works:

```typescript
// BAD - action calls mutation
export const create = action({
  handler: async (ctx, args) => {
    return ctx.runMutation(api.items.insert, args)
  },
})

// GOOD - just use mutation directly
export const create = mutation({
  handler: async (ctx, args) => {
    return ctx.db.insert("items", args)
  },
})
```

## Step 7: Monitor After Changes

After optimizations:

1. Check dashboard Logs for improved times
2. Verify query patterns use indexes
3. Watch for new bottlenecks
4. Test with realistic data volumes

</process>

<performance_checklist>

- [ ] All queries use indexes (no .filter() on large tables)
- [ ] Results limited with .take() or pagination
- [ ] No N+1 query patterns
- [ ] Hot computed data denormalized
- [ ] No runQuery/runMutation inside queries
- [ ] Actions only for external APIs
- [ ] No redundant indexes
- [ ] Functions complete in <100ms
      </performance_checklist>

<success_criteria>
Performance is optimized when:

- [ ] All functions complete in <100ms
- [ ] No full table scans in logs
- [ ] All query patterns have indexes
- [ ] Result sets limited appropriately
- [ ] No N+1 query patterns
- [ ] Dashboard shows healthy metrics
      </success_criteria>
