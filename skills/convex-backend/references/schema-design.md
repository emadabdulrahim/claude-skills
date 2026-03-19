<overview>
Schema design in Convex defines your database structure with tables, validators, and indexes. Schemas provide runtime validation and end-to-end TypeScript type safety. While optional for prototyping, production apps should always define schemas.
</overview>

<schema_basics>
Schemas live in `convex/schema.ts` using `defineSchema` and `defineTable`:

```typescript
import { defineSchema, defineTable } from "convex/server"
import { v } from "convex/values"

export default defineSchema({
  users: defineTable({
    name: v.string(),
    email: v.string(),
    role: v.union(v.literal("admin"), v.literal("user")),
  })
    .index("by_email", ["email"])
    .index("by_role", ["role"]),

  messages: defineTable({
    authorId: v.id("users"),
    body: v.string(),
    channelId: v.id("channels"),
  })
    .index("by_channel", ["channelId"])
    .index("by_author", ["authorId"]),
})
```

Convex automatically adds system fields:

- `_id`: Unique document identifier (`Id<"tableName">`)
- `_creationTime`: Timestamp in milliseconds
  </schema_basics>

<validators>
<validator_types>
| Validator | Description | Example |
|-----------|-------------|---------|
| `v.string()` | String value | `name: v.string()` |
| `v.number()` | Number (int or float) | `age: v.number()` |
| `v.boolean()` | Boolean | `isActive: v.boolean()` |
| `v.bigint()` | BigInt for large integers | `balance: v.bigint()` |
| `v.bytes()` | Binary data | `data: v.bytes()` |
| `v.null()` | Null value | `deleted: v.null()` |
| `v.id("table")` | Reference to document | `userId: v.id("users")` |
| `v.array(v)` | Array of values | `tags: v.array(v.string())` |
| `v.object({})` | Nested object | `address: v.object({ city: v.string() })` |
| `v.optional(v)` | Optional field | `bio: v.optional(v.string())` |
| `v.union(v, v)` | One of multiple types | `status: v.union(v.literal("a"), v.literal("b"))` |
| `v.literal(val)` | Exact value | `type: v.literal("post")` |
| `v.any()` | Any Convex value | `metadata: v.any()` |
| `v.float64()` | 64-bit float (alias for `v.number()`) | `embedding: v.array(v.float64())` |
| `v.int64()` | 64-bit integer (BigInt, -2^63 to 2^63-1) | `counter: v.int64()` |
| `v.nullable(v)` | Value or null | `deletedAt: v.nullable(v.number())` |
| `v.record(kv, vv)` | Key-value map | `settings: v.record(v.string(), v.boolean())` |
</validator_types>

<reusable_validators>
Export validators from schema for reuse:

```typescript
// schema.ts
export const userFields = {
  name: v.string(),
  email: v.string(),
  role: v.union(v.literal("admin"), v.literal("user")),
}

export const messageFields = {
  body: v.string(),
  authorId: v.id("users"),
}

export default defineSchema({
  users: defineTable(userFields).index("by_email", ["email"]),
  messages: defineTable(messageFields).index("by_author", ["authorId"]),
})

// In functions - access via schema introspection
import schema from "./schema"
const { name, email } = schema.tables.users.validator.fields
```

</reusable_validators>

<convex_helpers_validators>
Use `convex-helpers/validators` for advanced patterns:

```typescript
import {
  literals,
  partial,
  nullable,
  brandedString,
  doc,
  typedV,
} from "convex-helpers/validators"
import schema from "./schema"

// Typed validator builder
const vv = typedV(schema)

// Branded strings for type safety
export const emailValidator = brandedString("email")
export type Email = Infer<typeof emailValidator>

// Nullable fields (null OR value) — prefer built-in v.nullable() in convex >=1.29
const optionalBalance = nullable(v.bigint())

// Literals shorthand
const status = literals("pending", "active", "archived")

// Partial for patch operations
const userPatch = partial(schema.tables.users.validator.fields)

// Document validator with system fields
const userDoc = doc(schema, "users")
```

</convex_helpers_validators>

<object_validator_methods>
`v.object()` returns a `VObject` with built-in composition methods for creating validator variations:

```typescript
const userValidator = v.object({
  name: v.string(),
  email: v.string(),
  profileUrl: v.optional(v.string()),
  status: v.union(v.literal("active"), v.literal("inactive")),
})

// .pick() — keep only specified fields
const publicUser = userValidator.pick("name", "profileUrl")

// .omit() — remove specified fields
const userWithoutStatus = userValidator.omit("status", "profileUrl")

// .partial() — make all fields optional (useful for patch/update args)
const userPatch = userValidator.partial()

// .extend() — add new fields to the validator
const userDocument = userValidator.extend({
  _id: v.id("users"),
  _creationTime: v.number(),
})

// Chain them together
const updateArgs = userValidator.omit("email").partial()
```

These methods work on any `v.object()` validator, including those accessed via `schema.tables.tableName.validator`.
</object_validator_methods>
</validators>

<indexes>
<index_basics>
Indexes optimize queries by pre-sorting documents. Define with `.index(name, fields)`:

```typescript
defineTable({
  channel: v.id("channels"),
  body: v.string(),
  user: v.id("users"),
})
  .index("by_channel", ["channel"])
  .index("by_channel_user", ["channel", "user"])
```

Every index automatically includes `_creationTime` as the final sort field.
</index_basics>

<compound_indexes>
Compound indexes support multiple fields. Order matters - queries must provide equality constraints in order:

```typescript
// Index: ["channel", "user"]
// VALID queries:
.withIndex("by_channel_user", q => q.eq("channel", id))
.withIndex("by_channel_user", q => q.eq("channel", id).eq("user", uid))

// INVALID - can't skip "channel":
.withIndex("by_channel_user", q => q.eq("user", uid))  // Won't use index
```

</compound_indexes>

<index_design_rules>
**Best practices:**

- Create indexes for all common query patterns
- Avoid redundant indexes (if you have `["a", "b"]`, you don't need `["a"]`)
- Use compound indexes to serve multiple query patterns
- Put high-cardinality fields first in compound indexes

**Limits:**

- Max 16 fields per index
- Max 32 indexes per table
- No duplicate fields in same index
  </index_design_rules>

<staged_indexes>
For large tables, create indexes asynchronously to avoid blocking deployments:

```typescript
.index("by_email", { fields: ["email"], staged: true })
```

Monitor backfill progress in dashboard. Remove `staged: true` once complete to enable queries.
</staged_indexes>

<search_indexes>
Full-text search indexes enable keyword search within string fields. Define with `.searchIndex(name, config)`:

```typescript
export default defineSchema({
  messages: defineTable({
    body: v.string(),
    channelId: v.id("channels"),
    authorId: v.id("users"),
  })
    .index("by_channel", ["channelId"])
    .searchIndex("search_body", {
      searchField: "body",
      filterFields: ["channelId"],
    }),
})
```

Query with `.withSearchIndex()` — results are returned in relevance order:

```typescript
// Search for messages matching "hello hi" in channel
const messages = await ctx.db
  .query("messages")
  .withSearchIndex("search_body", (q) =>
    q.search("body", "hello hi").eq("channelId", channelId)
  )
  .take(10)
```

**Constraints:**

- One `searchField` per index (must be a `v.string()` field)
- Zero or more `filterFields` for equality filtering (`.eq()` only)
- `.withSearchIndex()` is incompatible with `.withIndex()` and `.order()` on the same query (search defines its own relevance ordering)
- Use `.filter()` for additional non-indexed filtering after the search
- Supports `staged: true` for large tables (same as regular indexes)
  </search_indexes>

<vector_indexes>
Vector indexes enable semantic similarity search over embedding fields. Define with `.vectorIndex(name, config)`:

```typescript
export default defineSchema({
  documents: defineTable({
    text: v.string(),
    category: v.string(),
    embedding: v.array(v.float64()),
  }).vectorIndex("by_embedding", {
    vectorField: "embedding",
    dimensions: 1536,
    filterFields: ["category"],
  }),
})
```

Query with `ctx.vectorSearch()` — **only available in actions**, not queries or mutations:

```typescript
export const similarDocs = action({
  args: { query: v.string() },
  handler: async (ctx, args) => {
    // 1. Generate embedding from a third-party API (e.g. OpenAI)
    const embedding = await embed(args.query)

    // 2. Search for similar documents
    const results = await ctx.vectorSearch("documents", "by_embedding", {
      vector: embedding,
      limit: 16,
      filter: (q) => q.eq("category", "science"),
    })

    // 3. results contain { _id, _score } — load full docs if needed
    const docs = await ctx.runQuery(internal.documents.getByIds, {
      ids: results.map((r) => r._id),
    })
    return docs
  },
})
```

**Constraints:**

- `vectorField` must be typed as `v.array(v.float64())`
- `dimensions` must match the embedding model output size (e.g. 1536 for OpenAI `text-embedding-ada-002`)
- `limit` must be between 1 and 256
- Only available in actions (`ctx.vectorSearch`), not in queries or mutations
- Filter expressions support `.eq()` and `.or()` over `filterFields`
  </vector_indexes>
  </indexes>

<relationships>
<id_references>
Model relationships using `v.id("tableName")`:

```typescript
// One-to-many: User has many messages
messages: defineTable({
  authorId: v.id("users"),
  body: v.string(),
}).index("by_author", ["authorId"]),

// Many-to-many: Posts <-> Tags via junction table
postTags: defineTable({
  postId: v.id("posts"),
  tagId: v.id("tags"),
})
  .index("by_post", ["postId"])
  .index("by_tag", ["tagId"]),
```

</id_references>

<relationship_helpers>
Use `convex-helpers/server/relationships` for traversal:

```typescript
import {
  getOneFromOrThrow,
  getManyFrom,
  getManyViaOrThrow,
} from "convex-helpers/server/relationships"

// Get author for a message
const author = await getOneFromOrThrow(
  ctx.db,
  "users",
  "by_id",
  message.authorId
)

// Get all messages for a user
const messages = await getManyFrom(ctx.db, "messages", "by_author", userId)

// Get tags for a post via junction table
const tags = await getManyViaOrThrow(
  ctx.db,
  "postTags",
  "tagId",
  "postId",
  postId
)
```

</relationship_helpers>
</relationships>

<schema_patterns>
<discriminated_unions>
Use discriminated unions for polymorphic tables:

```typescript
defineTable(
  v.union(
    v.object({
      type: v.literal("text"),
      body: v.string(),
    }),
    v.object({
      type: v.literal("image"),
      storageId: v.id("_storage"),
      caption: v.optional(v.string()),
    })
  )
).index("by_type", ["type"])
```

</discriminated_unions>

<soft_deletes>
Implement soft deletes with a deletedAt field:

```typescript
defineTable({
  // ... fields
  deletedAt: v.optional(v.number()),
}).index("by_active", ["deletedAt"])

// Query active records
ctx.db
  .query("items")
  .withIndex("by_active", (q) => q.eq("deletedAt", undefined))
```

</soft_deletes>
</schema_patterns>

<anti_patterns>
**DON'T:**

- Use `v.any()` for fields that have known structure
- Create indexes you won't query
- Skip indexes on foreign key fields
- Use string IDs instead of `v.id("table")`
- Duplicate validator definitions across files

**DO:**

- Define validators once in schema, reuse everywhere
- Index all fields used in `.withIndex()` queries
- Use `v.nullable()` instead of `v.union(v.null(), ...)` for nullable fields
- Model relationships with `v.id()` references

**Nullable vs Optional:**

- `v.optional(v.string())` — field may be absent (`undefined`), like TypeScript's `?`
- `v.nullable(v.string())` — field is always present but may be `null`
- `v.optional(v.nullable(v.string()))` — field may be absent OR `null`
  </anti_patterns>
