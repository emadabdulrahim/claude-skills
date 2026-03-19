<overview>
The `convex-helpers` package provides utilities that complement the official Convex packages. It includes custom function builders, relationship helpers, triggers, advanced validators, filtering, Hono HTTP routing, CORS support, and more.
</overview>

<installation>
```bash
npm install convex-helpers
```
</installation>

<custom_functions>
<basic_custom_builders>
Create wrappers around query/mutation/action with shared logic:

```typescript
import {
  customQuery,
  customMutation,
  customAction,
} from "convex-helpers/server/customFunctions"
import {
  query as baseQuery,
  mutation as baseMutation,
} from "./_generated/server"

// Add user to context for all queries
export const query = customQuery(baseQuery, {
  args: {},
  input: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity()
    const user = identity
      ? await ctx.db
          .query("users")
          .withIndex("by_tokenId", (q) => q.eq("tokenId", identity.subject))
          .unique()
      : null
    return { ctx: { ...ctx, user }, args: {} }
  },
})

// Require authentication for mutations
export const authenticatedMutation = customMutation(baseMutation, {
  args: {},
  input: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity()
    if (!identity) throw new Error("Not authenticated")
    const user = await ctx.db
      .query("users")
      .withIndex("by_tokenId", (q) => q.eq("tokenId", identity.subject))
      .unique()
    if (!user) throw new Error("User not found")
    return { ctx: { ...ctx, user }, args: {} }
  },
})
```

</basic_custom_builders>

<noop_wrapper>
Use `NoOp` when you don't need to modify context:

```typescript
import { NoOp } from "convex-helpers/server/customFunctions"

// Just adds Zod validation without modifying context
const zodQuery = zCustomQuery(query, NoOp)
```

</noop_wrapper>

<role_based_builders>
Create role-specific builders:

```typescript
const adminQuery = customQuery(baseQuery, {
  args: {},
  input: async (ctx, args, { role }: { role: "admin" | "user" }) => {
    const user = await getUser(ctx)
    if (role === "admin" && user.role !== "admin") {
      throw new Error("Admin access required")
    }
    return { ctx: { ...ctx, user }, args: {} }
  },
})

export const listAllUsers = adminQuery({
  role: "admin",
  args: {},
  handler: async (ctx) => {
    return ctx.db.query("users").collect()
  },
})
```

</role_based_builders>

<custom_ctx_helper>
Use `customCtx` when you only need to modify the context (no extra args):

```typescript
import {
  customCtx,
  customQuery,
  customMutation,
} from "convex-helpers/server/customFunctions"
import { query, mutation } from "./_generated/server"

// Simple pattern: just add user to ctx
const authenticatedQuery = customQuery(
  query,
  customCtx(async (ctx) => {
    const user = await getUser(ctx)
    if (!user) throw new Error("Not authenticated")
    return { user }
  })
)

// The returned object is spread into ctx, so handlers get ctx.user
export const myQuery = authenticatedQuery({
  args: {},
  handler: async (ctx) => {
    // ctx.user is available and typed
    return ctx.db.query("items").collect()
  },
})
```

</custom_ctx_helper>

<on_success_callback>
The `input` function can return an optional `onSuccess` callback that runs
after the handler executes successfully. It has access to resources created
during input processing via closure.

```typescript
const myQueryBuilder = customQuery(query, {
  args: { apiToken: v.id("api_tokens") },
  input: async (ctx, args) => {
    const apiUser = await getApiUser(args.apiToken)
    const db = wrapDatabaseReader({ apiUser }, ctx.db, rlsRules)
    return {
      ctx: { db, apiUser },
      args: {},
      onSuccess: ({ args, result }) => {
        // Runs after handler completes successfully
        // Has access to apiUser via closure
        console.log(apiUser.name, args, result)
      },
    }
  },
})
```

The `onSuccess` callback receives `{ ctx, args, result }` where:

- `ctx` is the **original** ctx (before customization)
- `args` are the handler's final args
- `result` is the handler's return value

</on_success_callback>
</custom_functions>

<relationships>
<relationship_helpers>
Traverse relationships without writing repetitive queries.

**Index naming convention**: The index name should match the field name.
e.g., `defineTable({ userId: v.id("users") }).index("userId", ["userId"])`
The helpers also recognize a `by_` prefix (e.g., index `"by_userId"` for field `"userId"`).
If the index name matches the field name (or uses `by_` prefix), the field argument is optional.

```typescript
import {
  getOneFrom,
  getOneFromOrThrow,
  getManyFrom,
  getManyVia,
  getManyViaOrThrow,
} from "convex-helpers/server/relationships"
import { asyncMap } from "convex-helpers"

// Schema convention:
// defineTable({ userId: v.id("users"), ... }).index("userId", ["userId"])

// Get single related document (returns null if not found)
const profile = await getOneFrom(ctx.db, "profiles", "userId", user._id)

// Get single related document (throws if not found)
const profile = await getOneFromOrThrow(ctx.db, "profiles", "userId", user._id)

// Get all related documents (one-to-many)
const messages = await getManyFrom(ctx.db, "messages", "authorId", user._id)

// Get through junction table (many-to-many)
// getManyVia(db, joinTable, toField, indexName, value)
const categories = await getManyViaOrThrow(
  ctx.db,
  "postCategories", // Junction table
  "categoryId", // Field pointing to target document
  "postId", // Index on junction table (= field name)
  post._id // Value to look up
)

// Full composition example
const author = await getOneFromOrThrow(ctx.db, "authors", "userId", user._id)
const posts = await asyncMap(
  await getManyFrom(ctx.db, "posts", "authorId", author._id),
  async (post) => {
    const comments = await getManyFrom(ctx.db, "comments", "postId", post._id)
    const categories = await getManyViaOrThrow(
      ctx.db,
      "postCategories",
      "categoryId",
      "postId",
      post._id
    )
    return { ...post, comments, categories }
  }
)
```

</relationship_helpers>

<async_map>
Map over arrays with async operations:

```typescript
import { asyncMap } from "convex-helpers"

// Fetch author for each message
const messagesWithAuthors = await asyncMap(messages, async (message) => {
  const author = await ctx.db.get(message.authorId)
  return { ...message, author }
})
```

</async_map>
</relationships>

<triggers>
<trigger_basics>
Run code automatically when documents change:

```typescript
import { Triggers } from "convex-helpers/server/triggers"
import { DataModel } from "./_generated/dataModel"
import { customMutation } from "convex-helpers/server/customFunctions"
import { mutation as rawMutation } from "./_generated/server"

const triggers = new Triggers<DataModel>()

// Compute fullName whenever user changes
triggers.register("users", async (ctx, change) => {
  if (change.newDoc) {
    const fullName = `${change.newDoc.firstName} ${change.newDoc.lastName}`
    if (change.newDoc.fullName !== fullName) {
      await ctx.db.patch(change.id, { fullName })
    }
  }
})

// Cascading deletes
triggers.register("users", async (ctx, change) => {
  if (change.operation === "delete") {
    const messages = await ctx.db
      .query("messages")
      .withIndex("by_author", (q) => q.eq("authorId", change.id))
      .collect()
    await asyncMap(messages, (m) => ctx.db.delete(m._id))
  }
})

// Wrap mutation to enable triggers
export const mutation = customMutation(rawMutation, customCtx(triggers.wrapDB))
```

</trigger_basics>

<trigger_operations>
Available in trigger callbacks:

```typescript
triggers.register("tableName", async (ctx, change) => {
  change.operation // "insert" | "update" | "delete"
  change.id // Document ID
  change.oldDoc // Previous state (null for inserts)
  change.newDoc // New state (null for deletes)
})
```

</trigger_operations>

<trigger_caveats>

- Triggers don't run for dashboard edits or `npx convex import`
- Check for recursion when patching the same document
- Use scheduled functions for external side effects
  </trigger_caveats>
  </triggers>

<validators>
<validator_utilities>
```typescript
// Validator utilities come from "convex-helpers/validators"
import {
  literals,
  nullable,
  partial,
  brandedString,
  deprecated,
  doc,
  typedV,
} from "convex-helpers/validators"
// pick/omit are general utilities from the root package
import { pick, omit } from "convex-helpers"
import schema from "./schema"

// Literal union shorthand
const status = literals("pending", "active", "archived");
// Same as: v.union(v.literal("pending"), v.literal("active"), v.literal("archived"))

// Nullable (null OR value)
const optionalDate = nullable(v.number());

// Branded strings for type safety
const emailValidator = brandedString("email");
type Email = Infer<typeof emailValidator>;

// Mark deprecated fields
defineTable({
name: v.string(),
oldField: deprecated, // v.optional(v.any())
});

// Typed validator builder from schema
const vv = typedV(schema);

// Document validator with system fields
export const getUser = query({
args: { id: vv.id("users") },
returns: doc(schema, "users"),
handler: async (ctx, { id }) => ctx.db.get(id),
});

// Pick/omit fields (imported from "convex-helpers", not "convex-helpers/validators")
const nameAndEmail = pick(vv.doc("users").fields, ["name", "email"]);
const withoutPassword = omit(vv.doc("users").fields, ["passwordHash"]);

````
</validator_utilities>

<partial_validators>
For patch operations where any field is optional:

```typescript
import { partial } from "convex-helpers/validators";

export const updateUser = mutation({
  args: {
    id: v.id("users"),
    updates: v.object(partial(schema.tables.users.validator.fields)),
  },
  handler: async (ctx, { id, updates }) => {
    await ctx.db.patch(id, updates);
  },
});
````

</partial_validators>
</validators>

<filtering>
<filter_helper>
Apply custom filters to queries:

```typescript
import { filter } from "convex-helpers/server/filter"

// Filter with arbitrary TypeScript logic
export const getEvenCounters = query({
  handler: async (ctx) => {
    return filter(ctx.db.query("counters"), (c) => c.value % 2 === 0).collect()
  },
})

// Combine with ordering
export const getRecentLongMessages = query({
  handler: async (ctx) => {
    return filter(ctx.db.query("messages"), (m) => m.body.length > 100)
      .order("desc")
      .take(10)
  },
})
```

</filter_helper>

<filter_vs_index>
**Use indexes when possible** - filter runs in memory after fetching:

```typescript
// GOOD - index handles filtering efficiently
ctx.db
  .query("messages")
  .withIndex("by_channel", (q) => q.eq("channelId", id))
  .collect()

// OK - filter for complex logic indexes can't handle
filter(
  ctx.db
    .query("messages")
    .withIndex("by_channel", (q) => q.eq("channelId", id)),
  (m) => m.body.includes(searchTerm) && m.tags.length > 0
).collect()

// BAD - filter on full table scan
filter(ctx.db.query("messages"), (m) => m.channelId === id).collect()
```

</filter_vs_index>
</filtering>

<zod_validation>
<zod_setup>
Use Zod for complex validation:

```typescript
import { z } from "zod"
import { zCustomQuery, zCustomMutation, zid } from "convex-helpers/server/zod"
import { NoOp } from "convex-helpers/server/customFunctions"

const zodQuery = zCustomQuery(query, NoOp)
const zodMutation = zCustomMutation(mutation, NoOp)

export const createUser = zodMutation({
  args: {
    email: z.string().email(),
    age: z.number().min(0).max(150),
    role: z.enum(["admin", "user"]),
  },
  handler: async (ctx, args) => {
    // args.email is validated as email format
  },
})
```

</zod_setup>

<zod_convex_types>
Use `zid` for Convex ID validation:

```typescript
import { zid } from "convex-helpers/server/zod"

export const getMessage = zodQuery({
  args: {
    id: zid("messages"), // Validates as Convex ID
  },
  handler: async (ctx, { id }) => {
    return ctx.db.get(id)
  },
})
```

</zod_convex_types>
</zod_validation>

<row_level_security>
<rls_setup>

Rules are defined as a **function** that receives the query context and returns
per-table rule objects. Each rule function receives `(ctx, doc)` where `ctx` is
whatever you pass as the first argument to `wrapDatabaseReader`/`Writer`.

Supported rule types per table: `read`, `modify`, `insert`.

```typescript
import {
  customCtx,
  customMutation,
  customQuery,
} from "convex-helpers/server/customFunctions"
import {
  Rules,
  RLSConfig,
  wrapDatabaseReader,
  wrapDatabaseWriter,
} from "convex-helpers/server/rowLevelSecurity"
import { DataModel } from "./_generated/dataModel"
import { mutation, query, QueryCtx } from "./_generated/server"

// Rules is a function that receives ctx and returns per-table rules.
// Rule functions: (ctx, doc) => Promise<boolean>
// ctx is whatever you pass as arg1 to wrapDatabaseReader/Writer.
async function rlsRules(ctx: QueryCtx) {
  const identity = await ctx.auth.getUserIdentity()
  return {
    users: {
      read: async (_, user) => {
        if (!identity && user.age < 18) return false
        return true
      },
      insert: async (_, user) => {
        return true
      },
      modify: async (_, user) => {
        if (!identity) throw new Error("Must be authenticated to modify a user")
        return user.tokenIdentifier === identity.tokenIdentifier
      },
    },
    messages: {
      read: async (_, message) => {
        // Any rule logic — return true/false
        return true
      },
      modify: async (_, message) => {
        return message.authorId === identity?.subject
      },
    },
  } satisfies Rules<QueryCtx, DataModel>
}

// defaultPolicy: "allow" (default) or "deny"
// Tables with no rules use the defaultPolicy.
const config: RLSConfig = { defaultPolicy: "deny" }

// Use customCtx to wrap ctx.db with RLS
const queryWithRLS = customQuery(
  query,
  customCtx(async (ctx) => ({
    db: wrapDatabaseReader(ctx, ctx.db, await rlsRules(ctx), config),
  }))
)

const mutationWithRLS = customMutation(
  mutation,
  customCtx(async (ctx) => ({
    db: wrapDatabaseWriter(ctx, ctx.db, await rlsRules(ctx), config),
  }))
)
```

Key points:

- `wrapDatabaseReader(ctx, ctx.db, rules, config)` — first arg is the rule
  context (passed as `ctx` to rule functions), second is the raw `db`
- `wrapDatabaseWriter(ctx, ctx.db, rules, config)` — same pattern for mutations
- Rule functions: `read: (ctx, doc) => boolean`, `modify: (ctx, doc) => boolean`,
  `insert: (ctx, doc) => boolean`
- Use `satisfies Rules<Ctx, DataModel>` for type safety
- `RLSConfig` accepts `{ defaultPolicy: "allow" | "deny" }` (default: `"allow"`)

</rls_setup>
</row_level_security>

<hono_http_routing>
<hono_overview>
Hono is an optimized web framework for defining HTTP API endpoints in Convex.
It replaces the basic `httpRouter` with dynamic routes (`:param`), middleware,
input validation, and custom 404 responses. The integration lives in `convex-helpers/server/hono`.

```bash
npm install hono convex-helpers
```

</hono_overview>

<hono_basic_setup>
Replace the standard `httpRouter` with Hono in `convex/http.ts`:

```typescript
import { Hono } from "hono"
import { HonoWithConvex, HttpRouterWithHono } from "convex-helpers/server/hono"
import { ActionCtx } from "./_generated/server"

const app: HonoWithConvex<ActionCtx> = new Hono()

app.get("/", async (c) => {
  return c.json({ message: "Hello world!" })
})

export default new HttpRouterWithHono(app)
```

Key types:

- `HonoWithConvex<ActionCtx>` — A Hono app where `c.env` contains the Convex `ActionCtx` (provides `runQuery`, `runMutation`, `runAction`, `auth`, `storage`, `scheduler`)
- `HttpRouterWithHono` — Extends Convex's `HttpRouter`, bridging Hono routes to the Convex runtime and populating the Functions dashboard

</hono_basic_setup>

<hono_convex_context>
Access Convex operations through `c.env` inside Hono handlers:

```typescript
import { api, internal } from "./_generated/api"

// Run a query
app.get("/api/users/:userId", async (c) => {
  const userId = c.req.param("userId")
  const user = await c.env.runQuery(api.users.get, { userId })
  if (!user) return c.text("Not found", 404)
  return c.json(user)
})

// Run a mutation
app.post("/api/messages", async (c) => {
  const body = await c.req.json()
  const id = await c.env.runMutation(internal.messages.create, {
    body: body.text,
    authorId: body.authorId,
  })
  return c.json({ id }, 201)
})

// Run an action
app.post("/api/send-email", async (c) => {
  const { to, subject } = await c.req.json()
  await c.env.runAction(internal.email.send, { to, subject })
  return c.json({ sent: true })
})
```

</hono_convex_context>

<hono_dynamic_routes>
Hono supports dynamic path parameters with regex constraints:

```typescript
// Basic dynamic route
app.get("/api/posts/:postId", async (c) => {
  const postId = c.req.param("postId")
  // ...
})

// Regex-constrained parameter
app.get("/api/users/:userId{[0-9]+}", async (c) => {
  const userId = c.req.param("userId") // Only matches numeric IDs
  // ...
})

// Multiple parameters
app.get("/api/channels/:channelId/messages/:messageId", async (c) => {
  const channelId = c.req.param("channelId")
  const messageId = c.req.param("messageId")
  // ...
})
```

</hono_dynamic_routes>

<hono_middleware>
Register middleware with `.use()` for groups of routes:

```typescript
import { cors } from "hono/cors"

// CORS for all /api/* routes
app.use("/api/*", cors())

// CORS with specific config for /api2/*
app.use(
  "/api2/*",
  cors({
    origin: "https://mywebsite.com",
    allowHeaders: ["Content-Type", "Authorization"],
    allowMethods: ["POST", "GET", "OPTIONS"],
    maxAge: 600,
    credentials: true,
  })
)

// Custom auth middleware
app.use("/api/*", async (c, next) => {
  const identity = await c.env.auth.getUserIdentity()
  if (!identity) {
    return c.text("Unauthorized", 401)
  }
  c.set("identity", identity)
  await next()
})

// Custom 404
app.notFound((c) => {
  return c.json({ error: "Not found" }, 404)
})
```

</hono_middleware>

<hono_input_validation>
Use `@hono/zod-validator` for request body validation:

```typescript
import { z } from "zod"
import { zValidator } from "@hono/zod-validator"

app.post(
  "/api/messages",
  zValidator(
    "json",
    z.object({
      author: z.string().min(1),
      body: z.string().max(500),
    })
  ),
  async (c) => {
    const { author, body } = c.req.valid("json")
    await c.env.runMutation(api.messages.send, { author, body })
    return c.text("Sent!")
  }
)
```

</hono_input_validation>

<hono_with_traditional_routes>
`HttpRouterWithHono` supports both Hono and traditional Convex routes together.
Traditional routes (registered via `http.route()`) are checked first, with Hono
routes as fallback:

```typescript
const app: HonoWithConvex<ActionCtx> = new Hono()

// Hono routes
app.get("/api/users/:id", async (c) => {
  /* ... */
})

const http = new HttpRouterWithHono(app)

// Traditional routes take priority over Hono routes
http.route({
  path: "/webhooks/stripe",
  method: "POST",
  handler: stripeWebhookHandler,
})

export default http
```

This is useful when some routes (like webhooks) need the raw `httpAction` pattern
while API routes benefit from Hono's features.

</hono_with_traditional_routes>

<hono_dashboard>
Routes defined via Hono show up individually in the Convex dashboard Functions tab
(e.g., "GET /api/users/:userId" instead of generic "GET /\*"), making them easy
to monitor and debug.

</hono_dashboard>
</hono_http_routing>

<cors_support>
<cors_overview>
The `corsRouter` helper wraps `httpRouter` to automatically handle CORS preflight
(`OPTIONS`) requests and add CORS headers to responses. It supports global config
with per-route overrides.

Import: `convex-helpers/server/cors`

</cors_overview>

<cors_basic_setup>

```typescript
import { httpRouter } from "convex/server"
import { corsRouter } from "convex-helpers/server/cors"
import { httpAction } from "./_generated/server"

const http = httpRouter()

// Wrap with CORS — automatically handles OPTIONS preflight for each route
const cors = corsRouter(http, {
  allowedOrigins: [process.env.CLIENT_ORIGIN!],
  allowedHeaders: ["Content-Type", "Authorization"],
})

// Register routes via cors.route() — CORS headers added automatically
cors.route({
  path: "/api/data",
  method: "GET",
  handler: httpAction(async (ctx) => {
    const data = await ctx.runQuery(internal.data.list, {})
    return new Response(JSON.stringify(data), {
      headers: { "Content-Type": "application/json" },
    })
  }),
})

export default http
```

</cors_basic_setup>

<cors_config_options>
`CorsConfig` options:

| Option                | Type                                     | Default                   | Description                       |
| --------------------- | ---------------------------------------- | ------------------------- | --------------------------------- |
| `allowedOrigins`      | `string[] \| (req) => Promise<string[]>` | `["*"]`                   | Permitted origins                 |
| `allowedHeaders`      | `string[]`                               | `["Content-Type"]`        | Request headers to allow          |
| `exposedHeaders`      | `string[]`                               | `DEFAULT_EXPOSED_HEADERS` | Response headers browser can read |
| `allowCredentials`    | `boolean`                                | `false`                   | Permit cookies and auth headers   |
| `browserCacheMaxAge`  | `number`                                 | `86400`                   | Preflight cache seconds           |
| `enforceAllowOrigins` | `boolean`                                | `false`                   | Reject non-allowlisted origins    |
| `debug`               | `boolean`                                | `false`                   | Log CORS debugging info           |

</cors_config_options>

<cors_per_route_overrides>
Override CORS config for individual routes:

```typescript
const cors = corsRouter(http, {
  allowedOrigins: ["https://myapp.com"],
  allowedHeaders: ["Content-Type"],
})

// This route uses the global CORS config
cors.route({
  path: "/api/private",
  method: "POST",
  handler: privateHandler,
})

// This route overrides to allow any origin
cors.route({
  path: "/api/public",
  method: "GET",
  allowedOrigins: ["*"],
  handler: publicHandler,
})

// This route adds Authorization header
cors.route({
  path: "/api/authenticated",
  method: "POST",
  allowedHeaders: ["Content-Type", "Authorization"],
  handler: authHandler,
})
```

</cors_per_route_overrides>

<cors_with_auth>
When using authentication with CORS, you must include `"Authorization"` in
`allowedHeaders`, otherwise browsers will strip the header during preflight:

```typescript
const cors = corsRouter(http, {
  allowedOrigins: [process.env.CLIENT_ORIGIN!],
  allowedHeaders: ["Content-Type", "Authorization"],
})
```

</cors_with_auth>
</cors_support>

<pagination>
<pagination_overview>
Convex provides built-in cursor-based pagination via `.paginate()` and
`usePaginatedQuery`. The `convex-helpers` package extends this with `getPage`
for manual page control and `paginator` as a flexible drop-in replacement.

Import: `convex-helpers/server/pagination`

</pagination_overview>

<builtin_pagination>

### Built-in `.paginate()` API

The standard Convex pagination uses cursor-based pagination with reactive
updates handled automatically by the framework.

**Server: Define a paginated query**

```typescript
import { v } from "convex/values"
import { query } from "./_generated/server"
import { paginationOptsValidator } from "convex/server"

export const list = query({
  args: { paginationOpts: paginationOptsValidator },
  handler: async (ctx, args) => {
    return await ctx.db
      .query("messages")
      .order("desc")
      .paginate(args.paginationOpts)
  },
})
```

`paginationOptsValidator` validates an object with:

- `numItems: v.number()` — maximum documents per page (initial value only in reactive queries)
- `cursor: v.union(v.string(), v.null())` — cursor to fetch the next page (`null` for the first page)

**Client: `usePaginatedQuery` hook**

```tsx
import { usePaginatedQuery } from "convex/react"
import { api } from "../convex/_generated/api"

export function MessageList() {
  const { results, status, isLoading, loadMore } = usePaginatedQuery(
    api.messages.list,
    {},
    { initialNumItems: 5 }
  )
  return (
    <div>
      {results?.map(({ _id, body }) => (
        <div key={_id}>{body}</div>
      ))}
      <button onClick={() => loadMore(5)} disabled={status !== "CanLoadMore"}>
        Load More
      </button>
    </div>
  )
}
```

Return value of `usePaginatedQuery`:

- `results` — concatenated array of all loaded pages
- `status` — `"LoadingFirstPage"` | `"CanLoadMore"` | `"Exhausted"` | `"LoadingMore"`
- `isLoading` — boolean, true while fetching
- `loadMore(n)` — function to request the next page of `n` results

</builtin_pagination>

<pagination_result>

### `PaginationResult<T>`

The object returned by `.paginate()`:

| Property         | Type                                                       | Description                                         |
| ---------------- | ---------------------------------------------------------- | --------------------------------------------------- |
| `page`           | `T[]`                                                      | Array of documents for this page                    |
| `isDone`         | `boolean`                                                  | Whether this is the last page                       |
| `continueCursor` | `string`                                                   | Cursor to fetch the next page                       |
| `splitCursor`    | `string \| null` (optional)                                | Cursor to split the current page into two sub-pages |
| `pageStatus`     | `"SplitRecommended" \| "SplitRequired" \| null` (optional) | Indicates if the page is too large                  |

</pagination_result>

<split_cursor>

### `splitCursor`

A cursor returned in `PaginationResult` that allows splitting a page into two
smaller sub-pages. When present, the page range `(cursor, continueCursor]` can
be replaced by two pages: `(cursor, splitCursor]` and
`(splitCursor, continueCursor]`.

This is used internally by `usePaginatedQuery` to handle pages that grow too
large due to reactive updates (e.g., rapid inserts). You generally do not need
to use this directly unless building a custom pagination system.

</split_cursor>

<page_status>

### `pageStatus`

A field on `PaginationResult` that signals when a page has grown too large:

- **`null`** — The page is fine, no action needed.
- **`"SplitRecommended"`** — The query read a lot of data. The page should be
  split into two using `splitCursor` for better performance. `usePaginatedQuery`
  handles this automatically.
- **`"SplitRequired"`** — The query read so much data that `page` might be
  incomplete. Splitting via `splitCursor` is required for correctness.
  `usePaginatedQuery` handles this automatically; if using manual pagination,
  you must split the page.

</page_status>

<convex_helpers_get_page>

### `getPage` — Manual Page-Based Pagination

`getPage` provides fine-grained control over pagination using index keys instead
of opaque cursors. This enables use cases that built-in `.paginate()` cannot
handle: joins, unions, virtual scroll, page unloading, and bounded pages.

```typescript
import { getPage } from "convex-helpers/server/pagination"
```

**Basic usage (first page):**

```typescript
const { page, indexKeys, hasMore } = await getPage(ctx, {
  table: "messages",
})
```

**Next page (sequential navigation):**

```typescript
const {
  page: page2,
  indexKeys: indexKeys2,
  hasMore: hasMore2,
} = await getPage(ctx, {
  table: "messages",
  startIndexKey: indexKeys[indexKeys.length - 1],
})
```

**Custom index and page size:**

```typescript
import schema from "./schema"

const { page, indexKeys, hasMore } = await getPage(ctx, {
  table: "users",
  index: "by_name",
  schema,
  order: "desc",
  targetMaxRows: 50,
})
```

**Bounded page (stable range even as data changes):**

```typescript
const { page } = await getPage(ctx, {
  table: "messages",
  startIndexKey,
  endIndexKey,
})
```

**`PageRequest` options:**

| Option            | Type               | Default               | Description                                     |
| ----------------- | ------------------ | --------------------- | ----------------------------------------------- |
| `table`           | `string`           | (required)            | Table to query                                  |
| `startIndexKey`   | `IndexKey`         | `[]` (start of table) | Where the page starts                           |
| `startInclusive`  | `boolean`          | `false`               | Whether start key is inclusive                  |
| `endIndexKey`     | `IndexKey`         | `[]` (end of table)   | Where the page ends (overrides `targetMaxRows`) |
| `endInclusive`    | `boolean`          | `true`                | Whether end key is inclusive                    |
| `targetMaxRows`   | `number`           | `100`                 | Max rows when `endIndexKey` is not provided     |
| `absoluteMaxRows` | `number`           | unlimited             | Hard max rows even with `endIndexKey`           |
| `order`           | `"asc" \| "desc"`  | `"asc"`               | Sort direction                                  |
| `index`           | `string`           | `"by_creation_time"`  | Index to walk                                   |
| `schema`          | `SchemaDefinition` | —                     | Required if using a custom index                |
| `indexFields`     | `string[]`         | —                     | Alternative to `schema` for custom indexes      |

**`PageResponse`:**

| Field       | Type         | Description                                                                                         |
| ----------- | ------------ | --------------------------------------------------------------------------------------------------- |
| `page`      | `Document[]` | Documents in this page                                                                              |
| `hasMore`   | `boolean`    | Whether more data exists beyond this page                                                           |
| `indexKeys` | `IndexKey[]` | Index key per document — use `indexKeys[indexKeys.length - 1]` as `startIndexKey` for the next page |

</convex_helpers_get_page>

<convex_helpers_paginator>

### `paginator` — Drop-In `.paginate()` Replacement

`paginator` provides a familiar `.paginate()` API (like `ctx.db`) but with
additional capabilities: it can be called multiple times in one query/mutation
and works inside Convex components.

```typescript
import { paginator } from "convex-helpers/server/pagination"
import { paginationOptsValidator } from "convex/server"
import schema from "./schema"

export const list = query({
  args: { opts: paginationOptsValidator },
  handler: async (ctx, { opts }) => {
    // Standard:
    // return await ctx.db.query("messages").paginate(opts)

    // With paginator (same API):
    return await paginator(ctx.db, schema).query("messages").paginate(opts)
  },
})
```

**With index and ordering:**

```typescript
return await paginator(ctx.db, schema)
  .query("messages")
  .withIndex("by_channel", (q) => q.eq("channelId", channelId))
  .order("desc")
  .paginate(opts)
```

**Extra paginate options (beyond standard):**

```typescript
.paginate({
  ...opts,
  endCursor: previousContinueCursor, // Pin page end for reactive stability
  maximumRowsRead: 500,               // Limit rows read to avoid timeouts
})
```

**Key differences from built-in `.paginate()`:**

| Feature                    | Built-in `.paginate()` | `paginator`                             |
| -------------------------- | ---------------------- | --------------------------------------- |
| Multiple calls per query   | No                     | Yes                                     |
| Works in Convex components | No                     | Yes                                     |
| Reactive page tracking     | Automatic              | Manual (use `endCursor`)                |
| Cursors                    | Encrypted              | Not encrypted                           |
| `.filter()` support        | Yes                    | No (filter the returned `page` instead) |
| System tables              | Yes                    | No                                      |
| Schema requirement         | No                     | Yes                                     |

</convex_helpers_paginator>

<convex_helpers_stream_query>

### `streamQuery` — Async Generator for Full Iteration

`streamQuery` returns an async generator yielding `[document, indexKey]` pairs.
Useful for processing all documents in a range without loading everything into
memory at once.

```typescript
import { streamQuery } from "convex-helpers/server/pagination"

for await (const [doc, indexKey] of streamQuery(ctx, {
  table: "messages",
  index: "by_channel",
  schema,
  order: "desc",
})) {
  // Process each document one at a time
}
```

</convex_helpers_stream_query>

<convex_helpers_stream_api>

### `stream` / `mergedStream` — Advanced Stream Composition

The `stream()` function (also accessible via `paginator()`) creates a
`StreamDatabaseReader` that supports advanced stream operations.

```typescript
import { stream, mergedStream } from "convex-helpers/server/stream"
import schema from "./schema"
```

**Stream operations on `QueryStream`:**

| Method                          | Description                                    |
| ------------------------------- | ---------------------------------------------- |
| `.filterWith(predicate)`        | TypeScript filter applied before pagination    |
| `.map(mapper)`                  | Transform each document                        |
| `.flatMap(mapper, indexFields)` | Iterate inner streams per document (joins)     |
| `.distinct(fields)`             | First document per distinct index key values   |
| `.paginate(opts)`               | Paginate the stream                            |
| `.collect()`                    | Collect all results into an array              |
| `.take(n)`                      | Take first `n` results                         |
| `.first()`                      | Get first result or null                       |
| `.unique()`                     | Get exactly one result or null (throws if > 1) |

**Union pattern with `mergedStream`:**

```typescript
// Merge messages from multiple authors, sorted by creation time
const merged = mergedStream(
  [
    stream(ctx.db, schema)
      .query("messages")
      .withIndex("by_author", (q) => q.eq("author", "user1")),
    stream(ctx.db, schema)
      .query("messages")
      .withIndex("by_author", (q) => q.eq("author", "user2")),
    stream(ctx.db, schema)
      .query("messages")
      .withIndex("by_author", (q) => q.eq("author", "user3")),
  ],
  ["_creationTime"]
)

const results = await merged.paginate(opts)
```

**Join pattern with `.flatMap`:**

```typescript
// For each contact, get their messages
const contactMessages = stream(ctx.db, schema)
  .query("contacts")
  .withIndex("by_user", (q) => q.eq("userId", userId))
  .flatMap(
    async (contact) =>
      stream(ctx.db, schema)
        .query("messages")
        .withIndex("by_author", (q) => q.eq("author", contact.contactId)),
    ["author"]
  )
```

</convex_helpers_stream_api>

<pagination_choosing>

### Choosing a Pagination Approach

| Scenario                                   | Recommended Approach                         |
| ------------------------------------------ | -------------------------------------------- |
| Simple infinite scroll                     | Built-in `.paginate()` + `usePaginatedQuery` |
| Page-number navigation                     | `getPage` with stored `indexKeys`            |
| Virtual scroll / jump to position          | `getPage` with `startIndexKey`/`endIndexKey` |
| Multiple paginated queries in one function | `paginator`                                  |
| Union of multiple queries                  | `mergedStream`                               |
| Joins (paginated parent + children)        | `stream` + `.flatMap`                        |
| Unloading off-screen pages                 | `getPage` with bounded ranges                |
| Inside Convex components                   | `paginator`                                  |

</pagination_choosing>
</pagination>
