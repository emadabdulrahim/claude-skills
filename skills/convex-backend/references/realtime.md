<overview>
Convex queries are reactive by default - they automatically re-run and update clients when underlying data changes. This enables real-time applications without manual subscriptions or polling.
</overview>

<reactive_queries>
<how_reactivity_works>
When you use `useQuery`, Convex:

1. Executes the query and returns initial data
2. Tracks which documents the query read
3. Re-runs the query when any tracked document changes
4. Pushes new results to all subscribed clients

```typescript
// This query automatically updates when messages change
const messages = useQuery(api.messages.list, { channelId })
```

</how_reactivity_works>

<subscription_lifecycle>

```typescript
function ChatRoom({ channelId }: { channelId: Id<"channels"> }) {
  // Subscription created when component mounts
  const messages = useQuery(api.messages.list, { channelId });

  // undefined while loading
  if (messages === undefined) {
    return <Loading />;
  }

  // Automatically re-renders when messages change
  return (
    <ul>
      {messages.map((msg) => (
        <li key={msg._id}>{msg.body}</li>
      ))}
    </ul>
  );
  // Subscription cleaned up when component unmounts
}
```

</subscription_lifecycle>

<conditional_queries>
Skip queries conditionally by passing `"skip"` as the args parameter:

```typescript
// Query only runs when channelId is defined
const messages = useQuery(api.messages.list, channelId ? { channelId } : "skip")

// Multiple conditions
const user = useQuery(api.users.getByEmail, email ? { email } : "skip")

// When "skip" is passed, useQuery returns undefined and makes no backend calls
```

NOTE: Always use the string `"skip"` to disable a query. Do NOT pass `undefined` as
the args parameter -- `"skip"` is the official API for conditional queries in both
`convex/react` useQuery and `@convex-dev/react-query` convexQuery.

</conditional_queries>
</reactive_queries>

<optimistic_updates>
<basic_optimistic>
Update UI immediately before server confirms:

```typescript
import { useMutation } from "convex/react";

function SendMessage({ channelId }: { channelId: Id<"channels"> }) {
  const sendMessage = useMutation(api.messages.send).withOptimisticUpdate(
    (localStore, args) => {
      const { channelId, body } = args;

      // Get current query result
      const existingMessages = localStore.getQuery(api.messages.list, { channelId });

      if (existingMessages !== undefined) {
        // Create optimistic message
        const optimisticMessage = {
          _id: crypto.randomUUID() as Id<"messages">,
          _creationTime: Date.now(),
          channelId,
          body,
          authorId: "optimistic" as Id<"users">,
        };

        // Update local cache
        localStore.setQuery(api.messages.list, { channelId }, [
          ...existingMessages,
          optimisticMessage,
        ]);
      }
    }
  );

  return (
    <button onClick={() => sendMessage({ channelId, body: "Hello!" })}>
      Send
    </button>
  );
}
```

</basic_optimistic>

<optimistic_delete>

```typescript
const deleteMessage = useMutation(api.messages.delete).withOptimisticUpdate(
  (localStore, { messageId, channelId }) => {
    const messages = localStore.getQuery(api.messages.list, { channelId })

    if (messages !== undefined) {
      localStore.setQuery(
        api.messages.list,
        { channelId },
        messages.filter((m) => m._id !== messageId)
      )
    }
  }
)
```

</optimistic_delete>

<optimistic_update>

```typescript
const updateMessage = useMutation(api.messages.update).withOptimisticUpdate(
  (localStore, { messageId, channelId, body }) => {
    const messages = localStore.getQuery(api.messages.list, { channelId })

    if (messages !== undefined) {
      localStore.setQuery(
        api.messages.list,
        { channelId },
        messages.map((m) =>
          m._id === messageId ? { ...m, body, edited: true } : m
        )
      )
    }
  }
)
```

</optimistic_update>

<optimistic_caveats>

- Optimistic updates are local only - they roll back if mutation fails
- Use temporary IDs that won't conflict with real IDs
- Keep optimistic logic simple - complex transforms may diverge from server
- Server response always wins when it arrives
  </optimistic_caveats>
  </optimistic_updates>

<pagination>
<paginated_query>
Define a paginated query:

```typescript
import { paginationOptsValidator } from "convex/server"

export const list = query({
  args: {
    channelId: v.id("channels"),
    paginationOpts: paginationOptsValidator,
  },
  handler: async (ctx, { channelId, paginationOpts }) => {
    return ctx.db
      .query("messages")
      .withIndex("by_channel", (q) => q.eq("channelId", channelId))
      .order("desc")
      .paginate(paginationOpts)
  },
})
```

</paginated_query>

<use_paginated_query>
Use `usePaginatedQuery` hook:

```typescript
import { usePaginatedQuery } from "convex/react";

function MessageList({ channelId }: { channelId: Id<"channels"> }) {
  const { results, status, loadMore } = usePaginatedQuery(
    api.messages.list,
    { channelId },
    { initialNumItems: 20 }
  );

  return (
    <div>
      {results.map((msg) => (
        <Message key={msg._id} message={msg} />
      ))}

      {status === "CanLoadMore" && (
        <button onClick={() => loadMore(20)}>Load more</button>
      )}

      {status === "LoadingMore" && <Loading />}

      {status === "Exhausted" && <div>No more messages</div>}
    </div>
  );
}
```

</use_paginated_query>

<pagination_states>
| Status | Meaning |
|--------|---------|
| `"LoadingFirstPage"` | Initial load in progress |
| `"LoadingMore"` | Loading additional page |
| `"CanLoadMore"` | More data available |
| `"Exhausted"` | All data loaded |
</pagination_states>
</pagination>

<non_react_subscriptions>
<convex_http_client>
Use `ConvexHttpClient` for one-shot queries in server-side or non-reactive contexts
(API routes, scripts, server components, CLI tools):

```typescript
import { ConvexHttpClient } from "convex/browser"
import { api } from "../convex/_generated/api"

const client = new ConvexHttpClient(process.env.NEXT_PUBLIC_CONVEX_URL!)

// One-shot query (not reactive -- returns result and disconnects)
const messages = await client.query(api.messages.list, { channelId })

// Run a mutation
await client.mutation(api.messages.send, { channelId, body: "Hello!" })

// Run an action
const result = await client.action(api.ai.generate, { prompt: "..." })

// Authenticate if needed (pass a JWT token)
client.setAuth(token)
```

`ConvexHttpClient` does NOT subscribe to updates. Each call is a single request/response.
Use it for server-side data fetching, scripts, or anywhere you need a point-in-time read.

</convex_http_client>

<convex_client>
Use `ConvexClient` for reactive subscriptions outside React (vanilla JS, Node.js, Bun):

```typescript
import { ConvexClient } from "convex/browser"
import { api } from "../convex/_generated/api"

const client = new ConvexClient(process.env.CONVEX_URL!)

// Subscribe to updates -- returns an object that is also callable as unsubscribe
const subscription = client.onUpdate(
  api.messages.list,
  { channelId },
  (messages) => {
    console.log("Messages updated:", messages)
    renderMessages(messages)
  }
)

// The return value can be used as a function to unsubscribe:
subscription()

// Or destructured for more control:
const { getCurrentValue, unsubscribe } = client.onUpdate(
  api.messages.list,
  { channelId },
  (messages) => {
    console.log(messages)
  }
)
const currentMessages = getCurrentValue()
unsubscribe()
```

</convex_client>

<vanilla_js>

```typescript
// Initialize client
const client = new ConvexClient("https://your-deployment.convex.cloud")

// Authenticate if needed
await client.setAuth(fetchToken)

// Subscribe
const unsub = client.onUpdate(api.messages.list, { channelId }, (messages) => {
  document.getElementById("messages")!.innerHTML = messages
    .map((m) => `<div>${m.body}</div>`)
    .join("")
})

// Call mutations
await client.mutation(api.messages.send, { channelId, body: "Hello!" })

// Cleanup on page unload
window.addEventListener("beforeunload", () => unsub())
```

</vanilla_js>
</non_react_subscriptions>

<tanstack_query_integration>
The `@convex-dev/react-query` package integrates Convex's reactive system with TanStack Query,
giving you the familiar TanStack Query API (caching, devtools, isPending, error states) while
keeping Convex's real-time server-push updates (no polling).

<tanstack_setup>
Client setup -- create clients outside components to avoid recreation on re-renders:

```typescript
import { ConvexReactClient } from "convex/react"
import { ConvexQueryClient } from "@convex-dev/react-query"
import { QueryClient, QueryClientProvider } from "@tanstack/react-query"

// 1. Create the Convex client
const convexClient = new ConvexReactClient(process.env.NEXT_PUBLIC_CONVEX_URL!)

// 2. Create the bridge between Convex and TanStack Query
const convexQueryClient = new ConvexQueryClient(convexClient)

// 3. Create QueryClient with Convex's custom hash and query functions
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      queryKeyHashFn: convexQueryClient.hashFn(),
      queryFn: convexQueryClient.queryFn(),
    },
  },
})

// 4. Connect the two clients to enable reactive subscriptions
convexQueryClient.connect(queryClient)

// 5. Wrap your app
function App() {
  return (
    <ConvexProvider client={convexClient}>
      <QueryClientProvider client={queryClient}>
        {children}
      </QueryClientProvider>
    </ConvexProvider>
  )
}
```

</tanstack_setup>

<convex_query_helper>
Use `convexQuery()` to create reactive query options for TanStack Query's `useQuery`:

```typescript
import { useQuery } from "@tanstack/react-query"
import { convexQuery } from "@convex-dev/react-query"
import { api } from "../convex/_generated/api"

function MessageList({ channelId }: { channelId: Id<"channels"> }) {
  // Reactive -- automatically updates when server data changes
  const { data, isPending, error } = useQuery({
    ...convexQuery(api.messages.list, { channelId }),
    initialData: [],
    gcTime: 10000, // Unsubscribe after 10s with no observers
  })

  if (isPending) return <Loading />
  if (error) return <Error error={error} />

  return (
    <ul>
      {data.map((msg) => (
        <li key={msg._id}>{msg.body}</li>
      ))}
    </ul>
  )
}
```

Skip a query conditionally:

```typescript
const { data } = useQuery(
  convexQuery(api.messages.list, channelId ? { channelId } : "skip")
)
```

</convex_query_helper>

<convex_action_helper>
Use `convexAction()` for non-reactive one-shot action calls (external APIs, side effects):

```typescript
import { useQuery } from "@tanstack/react-query"
import { convexAction } from "@convex-dev/react-query"

// NOT reactive -- fetches once, follows normal TanStack Query refetch rules
const { data: weather } = useQuery(convexAction(api.weather.getCurrent, {}))
```

</convex_action_helper>

<convex_mutations>
Use `useConvexMutation` with TanStack Query's `useMutation`:

```typescript
import { useMutation } from "@tanstack/react-query"
import { useConvexMutation } from "@convex-dev/react-query"
import { api } from "../convex/_generated/api"

function SendMessage() {
  const { mutate, isPending } = useMutation({
    mutationFn: useConvexMutation(api.messages.send),
    onSuccess: () => console.log("Sent!"),
    onError: (error) => console.error(error),
  })

  return (
    <button onClick={() => mutate({ body: "Hello!" })} disabled={isPending}>
      {isPending ? "Sending..." : "Send"}
    </button>
  )
}
```

</convex_mutations>

<tanstack_benefits>
Benefits of TanStack Query + Convex:

- Familiar API if your team already knows TanStack Query
- Built-in loading/error/success states via `isPending`, `isError`, `error`
- React Query DevTools for debugging subscriptions
- `initialData` for instant renders before subscription data arrives
- `gcTime` to control when inactive subscriptions are cleaned up
- Convex subscriptions are still reactive (server-push, not polling)
- Optimistic updates work via both Convex's `localStore` API and TanStack's `onMutate`
  </tanstack_benefits>
  </tanstack_query_integration>

<server_side_rendering>
Convex provides first-class SSR support for Next.js via `convex/nextjs`.

<preload_query>
`preloadQuery` -- preload data in a Server Component, pass to a Client Component that
subscribes reactively. The client receives data instantly (no loading state) and then
stays in sync via Convex's reactive system.

```typescript
// app/chat/page.tsx (Server Component)
import { preloadQuery } from "convex/nextjs"
import { api } from "@lowside/backend/convex/_generated/api"
import { ChatRoom } from "./chat-room"

export default async function ChatPage({ params }: { params: { id: string } }) {
  const preloadedMessages = await preloadQuery(api.messages.list, {
    channelId: params.id as Id<"channels">,
  })

  return <ChatRoom preloadedMessages={preloadedMessages} />
}
```

```typescript
// app/chat/chat-room.tsx (Client Component)
"use client"

import { Preloaded, usePreloadedQuery } from "convex/react"
import { api } from "@lowside/backend/convex/_generated/api"

export function ChatRoom({
  preloadedMessages,
}: {
  preloadedMessages: Preloaded<typeof api.messages.list>
}) {
  // Instant data on first render, then reactive updates
  const messages = usePreloadedQuery(preloadedMessages)

  return (
    <ul>
      {messages.map((msg) => (
        <li key={msg._id}>{msg.body}</li>
      ))}
    </ul>
  )
}
```

NOTE: `preloadQuery` uses `cache: 'no-store'` internally, which opts the Server
Component out of static rendering. The page will always be dynamically rendered.

Pass an auth token for authenticated queries:

```typescript
import { preloadQuery } from "convex/nextjs"
import { getToken } from "@/lib/auth-server"

const token = await getToken()
const preloaded = await preloadQuery(
  api.items.list,
  { sortBy: "recent" },
  { token }
)
```

</preload_query>

<fetch_query>
`fetchQuery` -- fetch data server-side as a one-shot read (no reactivity). Use in
Server Components, Server Actions, and Route Handlers when you only need the data
once and do not need real-time updates.

```typescript
// app/api/messages/route.ts (Route Handler)
import { fetchQuery } from "convex/nextjs"
import { api } from "@lowside/backend/convex/_generated/api"

export async function GET(request: Request) {
  const messages = await fetchQuery(api.messages.list, { channelId })
  return Response.json(messages)
}
```

```typescript
// Server Component -- no reactivity, just data
import { fetchQuery } from "convex/nextjs"
import { api } from "@lowside/backend/convex/_generated/api"

export default async function StatsPage() {
  const stats = await fetchQuery(api.stats.get, {})
  return <div>Total users: {stats.userCount}</div>
}
```

Use `fetchQuery` when you do not need the data to update in real-time (static pages,
API routes, background jobs). Use `preloadQuery` + `usePreloadedQuery` when you want
SSR data that transitions to real-time on the client.

</fetch_query>

<ssr_summary>
| Function | Where | Reactive? | Use Case |
|---|---|---|---|
| `preloadQuery` | Server Component | Yes (client) | SSR + real-time on client |
| `fetchQuery` | Server Component / Route Handler / Server Action | No | One-shot server reads |
| `usePreloadedQuery` | Client Component | Yes | Consume preloaded data reactively |
| `ConvexHttpClient.query` | Anywhere (server/script) | No | Manual server-side fetching |
</ssr_summary>
</server_side_rendering>

<realtime_patterns>
<presence>
Track who's online using a presence table:

```typescript
// schema.ts
presence: defineTable({
  odels: v.id("users"),
  lastSeen: v.number(),
  status: v.union(v.literal("online"), v.literal("away")),
}).index("by_user", ["userId"]),

// Update presence periodically
export const heartbeat = mutation({
  handler: async (ctx) => {
    const existing = await ctx.db
      .query("presence")
      .withIndex("by_user", (q) => q.eq("userId", ctx.user._id))
      .unique();

    if (existing) {
      await ctx.db.patch(existing._id, {
        lastSeen: Date.now(),
        status: "online",
      });
    } else {
      await ctx.db.insert("presence", {
        userId: ctx.user._id,
        lastSeen: Date.now(),
        status: "online",
      });
    }
  },
});

// Query online users (those seen in last 60 seconds)
export const listOnline = query({
  handler: async (ctx) => {
    const cutoff = Date.now() - 60000;
    return ctx.db
      .query("presence")
      .filter((q) => q.gt(q.field("lastSeen"), cutoff))
      .collect();
  },
});
```

</presence>

<typing_indicators>

```typescript
// schema.ts
typing: defineTable({
  userId: v.id("users"),
  channelId: v.id("channels"),
  timestamp: v.number(),
})
  .index("by_channel", ["channelId"])
  .index("by_user_channel", ["userId", "channelId"]),

// Set typing status
export const setTyping = mutation({
  args: { channelId: v.id("channels") },
  handler: async (ctx, { channelId }) => {
    const existing = await ctx.db
      .query("typing")
      .withIndex("by_user_channel", (q) =>
        q.eq("userId", ctx.user._id).eq("channelId", channelId)
      )
      .unique();

    if (existing) {
      await ctx.db.patch(existing._id, { timestamp: Date.now() });
    } else {
      await ctx.db.insert("typing", {
        userId: ctx.user._id,
        channelId,
        timestamp: Date.now(),
      });
    }
  },
});

// Query who's typing (seen in last 3 seconds)
export const getTyping = query({
  args: { channelId: v.id("channels") },
  handler: async (ctx, { channelId }) => {
    const cutoff = Date.now() - 3000;
    return ctx.db
      .query("typing")
      .withIndex("by_channel", (q) => q.eq("channelId", channelId))
      .filter((q) => q.gt(q.field("timestamp"), cutoff))
      .collect();
  },
});
```

</typing_indicators>
</realtime_patterns>

<performance_tips>
**DO:**

- Use indexes for all reactive queries
- Limit result sizes with `.take()` or pagination
- Use optimistic updates for perceived speed
- Subscribe only to data the component needs

**DON'T:**

- Fetch entire tables reactively
- Create queries that read thousands of documents
- Subscribe to frequently-changing aggregate data
- Nest reactive queries (query results as args to other queries)
  </performance_tips>
