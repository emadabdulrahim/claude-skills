<overview>
Convex generates TypeScript types from your schema and function definitions, providing end-to-end type safety. Understanding these generated types and patterns helps write correct, well-typed code.
</overview>

<generated_types>
<data_model_types>
After defining a schema, Convex generates types in `_generated/dataModel.d.ts`:

```typescript
// Import generated types
import { Doc, Id } from "./_generated/dataModel";

// Doc<"tableName"> - Full document type with system fields
type User = Doc<"users">;
// { _id: Id<"users">, _creationTime: number, name: string, email: string, ... }

// Id<"tableName"> - Typed document ID
type UserId = Id<"users">;

// Use in components and helpers
function UserCard({ user }: { user: Doc<"users"> }) { ... }
function getUserById(id: Id<"users">) { ... }
```

</data_model_types>

<context_types>
Context types for helpers:

```typescript
import {
  QueryCtx,
  MutationCtx,
  ActionCtx,
  DatabaseReader,
  DatabaseWriter,
} from "./_generated/server"

// Query context - read-only database access
async function findUserByEmail(ctx: QueryCtx, email: string) {
  return ctx.db
    .query("users")
    .withIndex("by_email", (q) => q.eq("email", email))
    .unique()
}

// Mutation context - read/write database access
async function updateUser(
  ctx: MutationCtx,
  id: Id<"users">,
  updates: Partial<Doc<"users">>
) {
  await ctx.db.patch(id, updates)
}

// Action context - no direct db, can call other functions
async function processInAction(ctx: ActionCtx, data: string) {
  const result = await ctx.runQuery(internal.helpers.getData, { data })
  // ...
}
```

</context_types>

<api_types>
Generated API references:

```typescript
import { api, internal } from "./_generated/api"

// api - public functions callable from clients
api.users.get // Reference to users.ts > get query
api.messages.send // Reference to messages.ts > send mutation

// internal - internal functions only callable from other functions
internal.payments.process
internal.emails.send
```

</api_types>
</generated_types>

<infer_types>
<basic_infer>
Extract TypeScript types from validators using `Infer`:

```typescript
import { Infer, v } from "convex/values"

const userValidator = v.object({
  name: v.string(),
  email: v.string(),
  age: v.number(),
})

type User = Infer<typeof userValidator>
// { name: string; email: string; age: number }
```

</basic_infer>

<infer_from_schema>
Infer types from schema validators:

```typescript
// schema.ts
export const userFields = {
  name: v.string(),
  email: v.string(),
  role: v.union(v.literal("admin"), v.literal("user")),
};

// elsewhere
import { Infer } from "convex/values";
import { userFields } from "./schema";

type UserData = Infer<typeof v.object(userFields)>;
// { name: string; email: string; role: "admin" | "user" }
```

</infer_from_schema>

<infer_function_args>
Use Infer for shared argument types:

```typescript
const messageArgs = {
  channelId: v.id("channels"),
  body: v.string(),
  replyTo: v.optional(v.id("messages")),
};

type MessageArgs = Infer<typeof v.object(messageArgs)>;

// Reuse in multiple functions
export const sendMessage = mutation({
  args: messageArgs,
  handler: async (ctx, args: MessageArgs) => { ... },
});

export const draftMessage = mutation({
  args: messageArgs,
  handler: async (ctx, args: MessageArgs) => { ... },
});
```

</infer_function_args>
</infer_types>

<without_system_fields>
<insert_types>
For insert operations, omit system fields:

```typescript
import { WithoutSystemFields } from "convex/server"
import { Doc } from "./_generated/dataModel"

// Document without _id and _creationTime
type NewUser = WithoutSystemFields<Doc<"users">>

async function createUser(
  ctx: MutationCtx,
  data: NewUser
): Promise<Id<"users">> {
  return ctx.db.insert("users", data)
}
```

</insert_types>

<partial_updates>
For patch operations, make fields optional:

```typescript
type UserUpdate = Partial<WithoutSystemFields<Doc<"users">>>

async function updateUser(
  ctx: MutationCtx,
  id: Id<"users">,
  updates: UserUpdate
) {
  await ctx.db.patch(id, updates)
}
```

</partial_updates>
</without_system_fields>

<function_reference_types>
<typing_function_refs>
Type function references for scheduling and calling:

```typescript
import { FunctionReference } from "convex/server"

// Type a function reference
type SendEmailFn = FunctionReference<
  "action",
  "internal",
  { to: string; subject: string },
  void
>

// Use in helper
async function scheduleEmail(
  ctx: MutationCtx,
  fn: SendEmailFn,
  args: { to: string; subject: string }
) {
  await ctx.scheduler.runAfter(0, fn, args)
}
```

</typing_function_refs>
</function_reference_types>

<generic_helpers>
<typed_get_helper>
Create type-safe generic helpers:

```typescript
import { QueryCtx } from "./_generated/server"
import { Doc, Id, TableNames } from "./_generated/dataModel"

// Generic get-or-throw helper
async function getOrThrow<T extends TableNames>(
  ctx: QueryCtx,
  table: T,
  id: Id<T>
): Promise<Doc<T>> {
  const doc = await ctx.db.get(id)
  if (!doc) throw new ConvexError(`${table} not found: ${id}`)
  return doc
}

// Usage
const user = await getOrThrow(ctx, "users", userId) // Returns Doc<"users">
const message = await getOrThrow(ctx, "messages", messageId) // Returns Doc<"messages">
```

</typed_get_helper>

<typed_list_helper>

```typescript
async function listByField<T extends TableNames>(
  ctx: QueryCtx,
  table: T,
  index: string,
  field: string,
  value: any
): Promise<Doc<T>[]> {
  return ctx.db
    .query(table)
    .withIndex(index, (q) => q.eq(field, value))
    .collect()
}
```

</typed_list_helper>
</generic_helpers>

<client_types>
<react_component_types>
Type React components with Convex data:

```typescript
import { Doc, Id } from "../convex/_generated/dataModel";

// Props with full document
function MessageCard({ message }: { message: Doc<"messages"> }) {
  return <div>{message.body}</div>;
}

// Props with ID for fetching
function UserProfile({ userId }: { userId: Id<"users"> }) {
  const user = useQuery(api.users.get, { id: userId });
  if (!user) return <Loading />;
  return <div>{user.name}</div>;
}
```

</react_component_types>

<query_result_types>
Handle query loading states:

```typescript
import { useQuery } from "convex/react";

function MessageList({ channelId }: { channelId: Id<"channels"> }) {
  const messages = useQuery(api.messages.list, { channelId });

  // messages is Doc<"messages">[] | undefined
  if (messages === undefined) {
    return <Loading />;
  }

  return (
    <ul>
      {messages.map((msg) => (
        <li key={msg._id}>{msg.body}</li>
      ))}
    </ul>
  );
}
```

</query_result_types>
</client_types>

<convex_helpers_types>
<typed_v>
Use `typedV` for schema-aware validators:

```typescript
import { typedV, doc } from "convex-helpers/validators"
import schema from "./schema"

const vv = typedV(schema)

export const getUser = query({
  args: { id: vv.id("users") }, // Type-safe ID validator
  returns: doc(schema, "users"), // Return type from schema
  handler: async (ctx, { id }) => ctx.db.get(id),
})
```

</typed_v>

<relationship_types>
Types for relationship helpers:

```typescript
import { getManyFrom } from "convex-helpers/server/relationships"

// Returns Promise<Doc<"messages">[]>
const messages = await getManyFrom(ctx.db, "messages", "by_author", userId)
```

</relationship_types>
</convex_helpers_types>

<anti_patterns>
**DON'T:**

- Use `any` for Convex types - use generated types
- Duplicate validator shapes as TypeScript types
- Cast IDs between tables: `userId as Id<"messages">`
- Ignore undefined query results

**DO:**

- Import types from `_generated/dataModel`
- Use `Infer` to derive types from validators
- Use `WithoutSystemFields` for insert data
- Handle `undefined` query results properly
  </anti_patterns>
