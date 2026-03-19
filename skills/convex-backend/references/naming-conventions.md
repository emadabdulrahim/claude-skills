<overview>
Consistent naming conventions make Convex code readable and self-documenting. These patterns help both humans and AI understand code intent without reading implementation details.
</overview>

<function_naming>
<find_vs_get>
Use `find` for functions that might return null. Use `get` for functions that throw if not found:

```typescript
// Returns null if not found
export const findUserByEmail = query({
  args: { email: v.string() },
  handler: async (ctx, { email }) => {
    return ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", email))
      .unique() // Returns Doc | null
  },
})

// Throws if not found
export const getUserById = query({
  args: { id: v.id("users") },
  handler: async (ctx, { id }) => {
    const user = await ctx.db.get(id)
    if (!user) throw new Error("User not found")
    return user
  },
})

// Helper pattern
export async function findUser(ctx: QueryCtx, id: Id<"users">) {
  return ctx.db.get(id) // null if not found
}

export async function getUser(ctx: QueryCtx, id: Id<"users">) {
  const user = await ctx.db.get(id)
  if (!user) throw new ConvexError("User not found")
  return user // guaranteed non-null
}
```

</find_vs_get>

<list_for_arrays>
Use `list` prefix for functions returning arrays:

```typescript
// GOOD - clearly returns array
export const listAllPosts = query({ ... });
export const listUserMessages = query({ ... });
export const listActiveChannels = query({ ... });

// AVOID - ambiguous
export const getPosts = query({ ... });      // single or array?
export const fetchMessages = query({ ... }); // might suggest external API
```

</list_for_arrays>

<my_prefix>
Use `my` prefix for current-user scoped operations:

```typescript
// Scoped to authenticated user
export const listMyTodos = query({
  handler: async (ctx) => {
    const user = ctx.user // from custom builder
    return ctx.db
      .query("todos")
      .withIndex("by_owner", (q) => q.eq("ownerId", user._id))
      .collect()
  },
})

export const updateMyProfile = mutation({
  args: { name: v.optional(v.string()), bio: v.optional(v.string()) },
  handler: async (ctx, args) => {
    await ctx.db.patch(ctx.user._id, args)
  },
})
```

</my_prefix>

<crud_verbs>
Standard verbs for CRUD operations:

| Verb     | Purpose                          | Example                       |
| -------- | -------------------------------- | ----------------------------- |
| `create` | Insert new entity                | `createUser`, `createMessage` |
| `update` | Modify existing entity           | `updateUser`, `updateMessage` |
| `delete` | Remove entity                    | `deleteUser`, `deleteMessage` |
| `get`    | Fetch single (throws if missing) | `getUser`, `getMessage`       |
| `find`   | Fetch single (null if missing)   | `findUserByEmail`             |
| `list`   | Fetch multiple                   | `listUsers`, `listMyMessages` |
| `has`    | Check existence (boolean)        | `hasAccess`, `hasPermission`  |

```typescript
export const createMessage = mutation({ ... });
export const updateMessage = mutation({ ... });
export const deleteMessage = mutation({ ... });
export const getMessage = query({ ... });
export const findMessageBySlug = query({ ... });
export const listMessages = query({ ... });
export const hasChannelAccess = query({ ... });
```

</crud_verbs>

<boolean_functions>
Prefix boolean-returning functions with `is` or `has`:

```typescript
// is - state/condition checking
export const isAdmin = query({
  handler: async (ctx) => ctx.user?.role === "admin",
});

export const isChannelMember = query({
  args: { channelId: v.id("channels") },
  handler: async (ctx, { channelId }) => {
    const membership = await ctx.db
      .query("memberships")
      .withIndex("by_user_channel", q =>
        q.eq("userId", ctx.user._id).eq("channelId", channelId)
      )
      .unique();
    return !!membership;
  },
});

// has - existence checking
export const hasUnreadMessages = query({ ... });
export const hasPermission = query({ ... });
```

</boolean_functions>

<action_verbs>
Use descriptive verbs for specific operations:

```typescript
// External API interactions
export const fetchWeatherData = action({ ... });    // External API
export const syncWithStripe = action({ ... });      // External sync

// Processing/transformation
export const parseImportFile = action({ ... });
export const processPayment = action({ ... });

// Sending/notifications
export const sendWelcomeEmail = action({ ... });
export const notifySubscribers = mutation({ ... });
```

</action_verbs>
</function_naming>

<variable_naming>
<time_suffixes>

```typescript
// At - specific point in time (timestamp)
const createdAt = Date.now()
const expiresAt = createdAt + 86400000
const lastLoginAt = user._creationTime

// Ms - duration in milliseconds
const timeoutMs = 5000
const delayMs = 100
const cacheTtlMs = 60 * 60 * 1000

// Seconds, Minutes when clearer
const sessionDurationSeconds = 3600
const pollIntervalMinutes = 5
```

</time_suffixes>

<unit_suffixes>
Append units to numerical variables:

```typescript
const widthPx = 1200
const marginPx = 16
const discountPercent = 20
const fileSizeBytes = 1024 * 1024
const temperatureCelsius = 22
const distanceKm = 5.5
```

</unit_suffixes>

<id_references>
Make ID relationships explicit:

```typescript
// Clear ownership
const ownerId: Id<"users"> = message.ownerId
const authorId: Id<"users"> = post.authorId
const channelId: Id<"channels"> = message.channelId

// In schemas
defineTable({
  authorId: v.id("users"), // NOT: author, userId
  channelId: v.id("channels"), // NOT: channel
  parentId: v.optional(v.id("messages")), // Self-reference
})
```

</id_references>

<array_naming>
Use plural nouns for arrays:

```typescript
const users = await ctx.db.query("users").collect();
const messageIds = messages.map(m => m._id);
const tagNames = ["typescript", "convex", "react"];

// NOT
const userList = ...;  // redundant "list"
const userArr = ...;   // abbreviations
```

</array_naming>
</variable_naming>

<file_naming>
<convex_files>

```
convex/
├── schema.ts              # Singular, describes content
├── functions.ts           # Custom builders
├── http.ts                # HTTP routes
├── crons.ts               # Scheduled jobs
│
├── users.ts               # Plural for entity endpoints
├── messages.ts
├── channels.ts
│
├── model/                 # Business logic
│   ├── users.ts           # Match endpoint file names
│   ├── messages.ts
│   └── permissions.ts
│
└── lib/                   # Utilities
    ├── auth.ts
    ├── errors.ts
    └── validators.ts
```

</convex_files>

<naming_rules>

- Use lowercase with hyphens for multi-word: `user-settings.ts`
- Match model files to their endpoint files
- Use singular for utility files: `auth.ts`, `errors.ts`
- Use plural for entity files: `users.ts`, `messages.ts`
  </naming_rules>
  </file_naming>

<schema_naming>
<table_names>
Use plural lowercase for table names:

```typescript
// GOOD
defineSchema({
  users: defineTable({ ... }),
  messages: defineTable({ ... }),
  channelMembers: defineTable({ ... }),  // camelCase for multi-word
});

// AVOID
defineSchema({
  User: defineTable({ ... }),      // PascalCase
  message: defineTable({ ... }),   // Singular
  channel_members: defineTable({ ... }),  // snake_case
});
```

</table_names>

<index*names>
Prefix with `by*` and list indexed fields:

```typescript
defineTable({ ... })
  .index("by_email", ["email"])
  .index("by_channel", ["channelId"])
  .index("by_author_createdAt", ["authorId", "_creationTime"])
  .index("by_status_priority", ["status", "priority"])
```

</index_names>

<field_names>
Use camelCase, be descriptive:

```typescript
defineTable({
  // IDs end with Id
  authorId: v.id("users"),
  channelId: v.id("channels"),

  // Booleans start with is/has
  isPublished: v.boolean(),
  hasAttachments: v.boolean(),

  // Timestamps end with At
  publishedAt: v.optional(v.number()),
  deletedAt: v.optional(v.number()),

  // Counts end with Count
  viewCount: v.number(),
  likeCount: v.number(),
})
```

</field_names>
</schema_naming>
