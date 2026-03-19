# Workflow: Add HTTP Endpoints

<required_reading>
**Read these reference files NOW:**

1. references/functions.md
2. references/authentication.md
3. references/convex-helpers.md (Hono and CORS sections)
   </required_reading>

<process>
## Step 1: Create HTTP Router

Create `convex/http.ts`:

```typescript
import { httpRouter } from "convex/server"
import { httpAction } from "./_generated/server"

const http = httpRouter()

export default http
```

## Step 2: Add Routes

### Basic GET endpoint:

```typescript
http.route({
  path: "/api/health",
  method: "GET",
  handler: httpAction(async () => {
    return new Response(JSON.stringify({ status: "ok" }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    })
  }),
})
```

### POST endpoint with body:

```typescript
http.route({
  path: "/api/messages",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    const body = await request.json()
    const { channelId, body: messageBody } = body

    const messageId = await ctx.runMutation(internal.messages.create, {
      channelId,
      body: messageBody,
    })

    return new Response(JSON.stringify({ id: messageId }), {
      status: 201,
      headers: { "Content-Type": "application/json" },
    })
  }),
})
```

### Dynamic path parameters (pathPrefix):

```typescript
http.route({
  pathPrefix: "/api/messages/",
  method: "GET",
  handler: httpAction(async (ctx, request) => {
    const url = new URL(request.url)
    const messageId = url.pathname.split("/").pop()

    const message = await ctx.runQuery(internal.messages.get, {
      id: messageId,
    })

    if (!message) {
      return new Response("Not found", { status: 404 })
    }

    return new Response(JSON.stringify(message), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    })
  }),
})
```

> **Tip:** For richer routing (regex path params, middleware, validation), use **Hono** integration instead of `pathPrefix`. See Step 7.

## Step 3: Handle Webhooks

### Stripe webhook:

```typescript
http.route({
  path: "/webhooks/stripe",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    const signature = request.headers.get("stripe-signature")
    const body = await request.text()

    // Verify signature
    const event = stripe.webhooks.constructEvent(
      body,
      signature!,
      process.env.STRIPE_WEBHOOK_SECRET!
    )

    // Handle event
    switch (event.type) {
      case "checkout.session.completed":
        await ctx.runMutation(internal.orders.markPaid, {
          sessionId: event.data.object.id,
        })
        break
    }

    return new Response("OK", { status: 200 })
  }),
})
```

### Clerk webhook:

```typescript
import { Webhook } from "svix"

http.route({
  path: "/webhooks/clerk",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    const body = await request.text()
    const headers = {
      "svix-id": request.headers.get("svix-id")!,
      "svix-timestamp": request.headers.get("svix-timestamp")!,
      "svix-signature": request.headers.get("svix-signature")!,
    }

    const wh = new Webhook(process.env.CLERK_WEBHOOK_SECRET!)
    const event = wh.verify(body, headers)

    switch (event.type) {
      case "user.created":
        await ctx.runMutation(internal.users.createFromWebhook, {
          clerkId: event.data.id,
          email: event.data.email_addresses[0]?.email_address,
        })
        break
    }

    return new Response("OK", { status: 200 })
  }),
})
```

## Step 4: Add CORS Support

### Option A: Using `corsRouter` from convex-helpers (recommended)

```typescript
import { httpRouter } from "convex/server"
import { corsRouter } from "convex-helpers/server/cors"
import { httpAction } from "./_generated/server"

const http = httpRouter()

// Wrap httpRouter with CORS — handles OPTIONS preflight automatically
const cors = corsRouter(http, {
  allowedOrigins: [process.env.CLIENT_ORIGIN!],
  // Defaults: allowedHeaders: ["Content-Type"], browserCacheMaxAge: 86400
})

// Register routes through `cors.route()` instead of `http.route()`
cors.route({
  path: "/api/messages",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    const body = await request.json()
    const result = await ctx.runMutation(internal.messages.create, body)
    return new Response(JSON.stringify(result), {
      status: 201,
      headers: { "Content-Type": "application/json" },
    })
  }),
})

// Per-route CORS overrides
cors.route({
  path: "/api/public",
  method: "GET",
  allowedOrigins: ["*"], // Override for this route only
  handler: httpAction(async () => {
    return new Response(JSON.stringify({ public: true }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    })
  }),
})

export default http
```

`CorsConfig` options:
| Option | Default | Description |
|--------|---------|-------------|
| `allowedOrigins` | `["*"]` | Permitted domains, or `(req) => Promise<string[]>` |
| `allowedHeaders` | `["Content-Type"]` | Request headers to allow (add `"Authorization"` for auth) |
| `exposedHeaders` | `DEFAULT_EXPOSED_HEADERS` | Response headers to expose to browser |
| `allowCredentials` | `false` | Permit cookies and auth headers |
| `browserCacheMaxAge` | `86400` | Preflight cache duration (seconds) |
| `enforceAllowOrigins` | `false` | Reject requests from non-allowlisted origins |
| `debug` | `false` | Log CORS debugging info |

### Option B: Manual CORS headers

```typescript
function corsHeaders(origin: string) {
  return {
    "Access-Control-Allow-Origin": origin,
    "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization",
  }
}

// Preflight handler — must be registered for each path
http.route({
  path: "/api/messages",
  method: "OPTIONS",
  handler: httpAction(async (ctx, request) => {
    const origin = request.headers.get("Origin") ?? "*"
    return new Response(null, {
      status: 204,
      headers: corsHeaders(origin),
    })
  }),
})

// Actual endpoint — include CORS headers in every response
http.route({
  path: "/api/messages",
  method: "POST",
  handler: httpAction(async (ctx, request) => {
    const origin = request.headers.get("Origin") ?? "*"
    const body = await request.json()
    const result = await ctx.runMutation(internal.messages.create, body)

    return new Response(JSON.stringify(result), {
      status: 201,
      headers: {
        "Content-Type": "application/json",
        ...corsHeaders(origin),
      },
    })
  }),
})
```

## Step 5: Add Authentication to HTTP Endpoints

HTTP actions do NOT automatically read authentication from queries/mutations context.
The caller must send a JWT in the `Authorization: Bearer <token>` header, and Convex
will parse it and make it available via `ctx.auth.getUserIdentity()`.

**How it works:**

1. Client sends `Authorization: Bearer <jwt>` header in the request
2. Convex runtime parses the JWT from the header automatically
3. `ctx.auth.getUserIdentity()` returns the identity if the JWT is valid, or `null` otherwise

You do NOT need to manually extract or validate the token yourself — Convex handles
JWT parsing from the Authorization header internally. You just need to call
`ctx.auth.getUserIdentity()` and check for `null`.

```typescript
http.route({
  path: "/api/me",
  method: "GET",
  handler: httpAction(async (ctx, request) => {
    // Convex automatically reads the Authorization: Bearer <jwt> header
    // and makes the identity available via ctx.auth.getUserIdentity()
    const identity = await ctx.auth.getUserIdentity()
    if (!identity) {
      return new Response("Unauthorized", { status: 401 })
    }

    const user = await ctx.runQuery(internal.users.getByTokenId, {
      tokenId: identity.tokenIdentifier,
    })

    return new Response(JSON.stringify(user), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    })
  }),
})
```

**Client-side: sending the token:**

```typescript
// Get the JWT from your auth provider (Clerk, Auth0, Better Auth, etc.)
const token = await authClient.getToken()

const response = await fetch("https://<deployment>.convex.site/api/me", {
  headers: {
    Authorization: `Bearer ${token}`,
  },
})
```

**Common gotchas with HTTP action auth:**

- If `getUserIdentity()` returns `null`, check that your auth provider's JWT issuer
  domain matches what's in `convex/auth.config.ts`
- CORS can strip the `Authorization` header if the preflight response does not
  include `Authorization` in `Access-Control-Allow-Headers`. Make sure your CORS
  config includes it:
  ```typescript
  cors = corsRouter(http, {
    allowedOrigins: [process.env.CLIENT_ORIGIN!],
    allowedHeaders: ["Content-Type", "Authorization"],
  })
  ```
- The JWT must be from your configured auth provider — arbitrary tokens will not work
- Use `console.log(await ctx.auth.getUserIdentity())` in the handler to debug

## Step 6: Access HTTP Endpoints

Endpoints are available at:

```
https://<deployment-name>.convex.site/api/...
```

Find your deployment URL in:

- Dashboard → Settings → URL
- Or `.env.local` → `CONVEX_URL` (change `.cloud` to `.site`)

## Step 7: Hono Integration (Advanced Routing)

For projects needing dynamic routes, middleware, input validation, or custom 404
pages, use Hono with the `convex-helpers` adapter instead of raw `httpRouter`.

See `references/convex-helpers.md` for the full Hono reference.

### Quick setup:

```bash
npm install hono convex-helpers
```

```typescript
// convex/http.ts
import { Hono } from "hono"
import { HonoWithConvex, HttpRouterWithHono } from "convex-helpers/server/hono"
import { ActionCtx } from "./_generated/server"
import { api } from "./_generated/api"

const app: HonoWithConvex<ActionCtx> = new Hono()

app.get("/api/health", async (c) => {
  return c.json({ status: "ok" })
})

app.get("/api/users/:userId", async (c) => {
  const userId = c.req.param("userId")
  const user = await c.env.runQuery(api.users.get, { userId })
  if (!user) return c.text("Not found", 404)
  return c.json(user)
})

export default new HttpRouterWithHono(app)
```

### Combining Hono with traditional routes:

```typescript
const app: HonoWithConvex<ActionCtx> = new Hono()
// ... define Hono routes ...

const http = new HttpRouterWithHono(app)

// Traditional routes are checked FIRST, then Hono routes as fallback
http.route({
  path: "/webhooks/stripe",
  method: "POST",
  handler: stripeWebhookHandler,
})

export default http
```

## Step 8: Verify

1. Deploy: `npx convex dev`
2. Check dashboard Functions tab for HTTP routes
3. Test with curl:

```bash
curl https://your-deployment.convex.site/api/health
```

</process>

<anti_patterns>
**Avoid:**

- Not validating webhook signatures
- Missing CORS headers for browser access (use `corsRouter` or add `OPTIONS` handlers)
- Using `api.*` instead of `internal.*` in HTTP handlers (exposes functions publicly)
- Not handling errors properly
- Forgetting `Access-Control-Allow-Headers: Authorization` when using auth with CORS
- Manually parsing the JWT — let `ctx.auth.getUserIdentity()` handle it
- Assuming auth works without sending the `Authorization: Bearer` header from the client
  </anti_patterns>

<success_criteria>
HTTP endpoints complete when:

- [ ] Routes defined in `convex/http.ts`
- [ ] Webhooks verify signatures
- [ ] CORS configured for browser access (preferably via `corsRouter`)
- [ ] Authentication working for protected routes (`Authorization` header + `getUserIdentity()`)
- [ ] Error responses return proper status codes
- [ ] Endpoints accessible at `.convex.site` URL
      </success_criteria>
