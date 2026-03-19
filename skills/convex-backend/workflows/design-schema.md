# Workflow: Design Database Schema

<required_reading>
**Read these reference files NOW before designing:**

1. references/schema-design.md
2. references/naming-conventions.md
3. references/best-practices.md
   </required_reading>

<process>
## Step 1: Identify Entities

List the main entities in your application:

- What data does your app store?
- What are the relationships between entities?
- What queries will you need to run?

Example for a chat app:

- Users (profiles, auth)
- Channels (chat rooms)
- Messages (in channels)
- Memberships (user-channel relationship)

## Step 2: Design Tables

For each entity, define fields and their types:

```typescript
// convex/schema.ts
import { defineSchema, defineTable } from "convex/server"
import { v } from "convex/values"

// Export validators for reuse in functions
export const userFields = {
  tokenId: v.string(),
  name: v.string(),
  email: v.string(),
  avatarUrl: v.optional(v.string()),
  role: v.union(v.literal("admin"), v.literal("user")),
}

export const channelFields = {
  name: v.string(),
  description: v.optional(v.string()),
  isPrivate: v.boolean(),
  createdBy: v.id("users"),
}

export const messageFields = {
  channelId: v.id("channels"),
  authorId: v.id("users"),
  body: v.string(),
  editedAt: v.optional(v.number()),
}

export const membershipFields = {
  userId: v.id("users"),
  channelId: v.id("channels"),
  role: v.union(v.literal("owner"), v.literal("member")),
  joinedAt: v.number(),
}

export default defineSchema({
  users: defineTable(userFields),
  channels: defineTable(channelFields),
  messages: defineTable(messageFields),
  memberships: defineTable(membershipFields),
})
```

## Step 3: Plan Indexes

For each table, identify queries and create indexes:

**Questions to ask:**

- How will you query this table?
- What filters will you use?
- What order do you need results in?

```typescript
export default defineSchema({
  users: defineTable(userFields)
    .index("by_tokenId", ["tokenId"]) // Auth lookup
    .index("by_email", ["email"]), // Email lookup

  channels: defineTable(channelFields).index("by_createdBy", ["createdBy"]), // User's channels

  messages: defineTable(messageFields).index("by_channel", ["channelId"]), // Messages in channel

  memberships: defineTable(membershipFields)
    .index("by_user", ["userId"]) // User's memberships
    .index("by_channel", ["channelId"]) // Channel members
    .index("by_user_channel", ["userId", "channelId"]), // Specific membership
})
```

## Step 4: Handle Relationships

**One-to-Many:**

```typescript
// User has many messages
messages: defineTable({
  authorId: v.id("users"),  // Foreign key
  body: v.string(),
}).index("by_author", ["authorId"]),
```

**Many-to-Many (junction table):**

```typescript
// Users <-> Channels through memberships
memberships: defineTable({
  userId: v.id("users"),
  channelId: v.id("channels"),
})
  .index("by_user", ["userId"])
  .index("by_channel", ["channelId"])
  .index("by_user_channel", ["userId", "channelId"]),
```

**One-to-One:**

```typescript
// User has one profile
profiles: defineTable({
  userId: v.id("users"),  // Unique foreign key
  bio: v.string(),
}).index("by_user", ["userId"]),
```

## Step 5: Add Compound Indexes

If you query by multiple fields together:

```typescript
// Query: messages in channel X by user Y
messages: defineTable({ ... })
  .index("by_channel_author", ["channelId", "authorId"]),

// Usage:
ctx.db.query("messages")
  .withIndex("by_channel_author", q =>
    q.eq("channelId", channelId).eq("authorId", userId)
  )
```

## Step 6: Validate Schema Design

Run checklist:

- [ ] Every table has a clear purpose
- [ ] All foreign keys use `v.id("tableName")`
- [ ] Indexes exist for all query patterns
- [ ] No redundant indexes (compound index can serve single-field queries)
- [ ] Field names follow conventions (camelCase, suffixes like `Id`, `At`)
- [ ] Validators exported for reuse

## Step 7: Deploy and Test

```bash
npx convex dev
```

Check dashboard to verify:

- Tables created correctly
- Indexes showing in schema
- No deployment errors

</process>

<anti_patterns>
**Avoid:**

- Creating indexes you won't query
- Using string IDs instead of `v.id("table")`
- Defining validators in multiple places
- Using `v.any()` when structure is known
- Creating separate indexes when compound index works
  </anti_patterns>

<success_criteria>
Schema design is complete when:

- [ ] All entities have tables defined
- [ ] All relationships modeled with `v.id()` references
- [ ] Indexes exist for every query pattern
- [ ] Validators exported for reuse in functions
- [ ] Schema deploys without errors
- [ ] No redundant indexes
      </success_criteria>
