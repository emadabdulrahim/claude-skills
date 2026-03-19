<overview>
Well-organized Convex code separates concerns: thin endpoint wrappers call rich helper functions, validators are defined once and reused, and custom function builders handle cross-cutting concerns like authentication.
</overview>

<project_structure>
<recommended_layout>

```
convex/
├── _generated/           # Auto-generated (don't edit)
│   ├── api.d.ts
│   ├── dataModel.d.ts
│   └── server.d.ts
├── schema.ts             # Schema + exported validators
├── functions.ts          # Custom query/mutation/action builders
├── http.ts               # HTTP endpoints
├── crons.ts              # Scheduled jobs
│
├── model/                # Business logic helpers
│   ├── users.ts
│   ├── messages.ts
│   └── permissions.ts
│
├── lib/                  # Shared utilities
│   ├── auth.ts
│   ├── errors.ts
│   └── validators.ts
│
└── [feature].ts          # Thin endpoint files
    ├── users.ts
    ├── messages.ts
    └── channels.ts
```

</recommended_layout>

<file_responsibilities>
**schema.ts** - Single source of truth for data structure:

```typescript
import { defineSchema, defineTable } from "convex/server"
import { v } from "convex/values"

// Export field validators for reuse
export const userFields = {
  name: v.string(),
  email: v.string(),
  role: v.union(v.literal("admin"), v.literal("user")),
}

export default defineSchema({
  users: defineTable(userFields).index("by_email", ["email"]),
})
```

**functions.ts** - Custom builders with auth/RLS:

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
```

**model/\*.ts** - Business logic as plain TypeScript:

```typescript
// model/users.ts
import { QueryCtx, MutationCtx } from "../_generated/server"
import { Id, Doc } from "../_generated/dataModel"

export async function findUserByEmail(
  ctx: QueryCtx,
  email: string
): Promise<Doc<"users"> | null> {
  return ctx.db
    .query("users")
    .withIndex("by_email", (q) => q.eq("email", email))
    .unique()
}

export async function createUser(
  ctx: MutationCtx,
  data: { name: string; email: string }
): Promise<Id<"users">> {
  const existing = await findUserByEmail(ctx, data.email)
  if (existing) throw new Error("Email already registered")
  return ctx.db.insert("users", { ...data, role: "user" })
}
```

**[feature].ts** - Thin endpoint wrappers:

```typescript
// users.ts
import { query, mutation } from "./functions"
import { v } from "convex/values"
import { findUserByEmail, createUser } from "./model/users"

export const getByEmail = query({
  args: { email: v.string() },
  handler: async (ctx, { email }) => {
    return findUserByEmail(ctx, email)
  },
})

export const create = mutation({
  args: { name: v.string(), email: v.string() },
  handler: async (ctx, args) => {
    return createUser(ctx, args)
  },
})
```

</file_responsibilities>
</project_structure>

<custom_function_builders>
<basic_builder>
Create authenticated query/mutation builders:

```typescript
// functions.ts
import {
  customQuery,
  customMutation,
} from "convex-helpers/server/customFunctions"
import {
  query as baseQuery,
  mutation as baseMutation,
} from "./_generated/server"
import { QueryCtx, MutationCtx } from "./_generated/server"
import { Doc } from "./_generated/dataModel"

// Extend context type
type AuthQueryCtx = QueryCtx & { user: Doc<"users"> | null }
type AuthMutationCtx = MutationCtx & { user: Doc<"users"> }

async function getCurrentUser(ctx: QueryCtx): Promise<Doc<"users"> | null> {
  const identity = await ctx.auth.getUserIdentity()
  if (!identity) return null
  return ctx.db
    .query("users")
    .withIndex("by_tokenId", (q) => q.eq("tokenId", identity.subject))
    .unique()
}

export const query = customQuery(baseQuery, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    return { ctx: { ...ctx, user } as AuthQueryCtx, args: {} }
  },
})

export const authenticatedMutation = customMutation(baseMutation, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    if (!user) throw new Error("Authentication required")
    return { ctx: { ...ctx, user } as AuthMutationCtx, args: {} }
  },
})
```

</basic_builder>

<role_based_builder>
Add role-based access control:

```typescript
export const adminMutation = customMutation(baseMutation, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    if (!user) throw new Error("Authentication required")
    if (user.role !== "admin") throw new Error("Admin access required")
    return { ctx: { ...ctx, user }, args: {} }
  },
})

// Usage
export const deleteUser = adminMutation({
  args: { userId: v.id("users") },
  handler: async (ctx, { userId }) => {
    // ctx.user is guaranteed to be admin
    await ctx.db.delete(userId)
  },
})
```

</role_based_builder>

<row_level_security>
Wrap database with RLS rules:

```typescript
import {
  wrapDatabaseReader,
  wrapDatabaseWriter,
} from "convex-helpers/server/rowLevelSecurity"

const rlsRules = {
  messages: {
    read: async (ctx: AuthQueryCtx, doc: Doc<"messages">) => {
      // Users can only read messages in channels they belong to
      return ctx.user && doc.channelId === ctx.user.channelId
    },
    modify: async (ctx: AuthMutationCtx, doc: Doc<"messages">) => {
      // Users can only modify their own messages
      return doc.authorId === ctx.user._id
    },
  },
}

export const secureQuery = customQuery(baseQuery, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    const db = wrapDatabaseReader(ctx, ctx.db, rlsRules)
    return { ctx: { ...ctx, db, user }, args: {} }
  },
})
```

</row_level_security>
</custom_function_builders>

<helper_patterns>
<context_helpers>
Pass context to helpers, not raw db:

```typescript
// GOOD - helper receives full context
export async function getMessageWithAuthor(
  ctx: QueryCtx,
  messageId: Id<"messages">
) {
  const message = await ctx.db.get(messageId)
  if (!message) return null
  const author = await ctx.db.get(message.authorId)
  return { ...message, author }
}

// BAD - loses context features
export async function getMessageWithAuthor(
  db: DatabaseReader,
  messageId: Id<"messages">
) {
  // Can't access auth, storage, scheduler
}
```

</context_helpers>

<type_helpers>
Use generated types for helper signatures:

```typescript
import { QueryCtx, MutationCtx, ActionCtx } from "./_generated/server"
import { Doc, Id } from "./_generated/dataModel"
import { WithoutSystemFields } from "convex/server"

// For insert data (no _id, _creationTime)
type NewUser = WithoutSystemFields<Doc<"users">>

export async function createUser(
  ctx: MutationCtx,
  data: NewUser
): Promise<Id<"users">> {
  return ctx.db.insert("users", data)
}
```

</type_helpers>
</helper_patterns>

<import_rules>
<what_to_import>

```typescript
// From _generated - types and API references
import { query, mutation, action } from "./_generated/server" // ONLY in functions.ts
import { QueryCtx, MutationCtx, ActionCtx } from "./_generated/server"
import { Doc, Id } from "./_generated/dataModel"
import { api, internal } from "./_generated/api"

// From convex packages
import { v } from "convex/values"
import { defineSchema, defineTable } from "convex/server"
import { WithoutSystemFields } from "convex/server"
import { ConvexError } from "convex/values"

// From convex-helpers
import {
  customQuery,
  customMutation,
} from "convex-helpers/server/customFunctions"
import { filter } from "convex-helpers/server/filter"
import {
  getManyFrom,
  getOneFromOrThrow,
} from "convex-helpers/server/relationships"

// Your custom builders - everywhere else
import { query, mutation } from "./functions"
```

</what_to_import>

<import_anti_patterns>
**DON'T:**

```typescript
// In feature files - NEVER import raw builders
import { query, mutation } from "./_generated/server" // BAD

// ALWAYS import your custom builders
import { query, mutation } from "./functions" // GOOD
```

</import_anti_patterns>
</import_rules>

<eslint_config>
Enable these ESLint rules:

```json
{
  "extends": ["plugin:@convex-dev/recommended"],
  "rules": {
    "@typescript-eslint/no-floating-promises": "error",
    "@convex-dev/require-argument-validators": "error",
    "@convex-dev/no-old-registered-function-syntax": "error"
  }
}
```

These catch:

- Unawaited promises (silent failures)
- Missing argument validators
- Old `query(async () => {})` syntax
  </eslint_config>
