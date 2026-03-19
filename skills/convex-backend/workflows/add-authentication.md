# Workflow: Add Authentication

<required_reading>
**Read these reference files NOW before adding auth:**

1. references/authentication.md
2. references/code-organization.md
3. references/best-practices.md
   </required_reading>

<process>
## Step 1: Choose Auth Provider

| Provider       | Best For                                     | Setup Difficulty |
| -------------- | -------------------------------------------- | ---------------- |
| Clerk          | Next.js, React Native                        | Easiest          |
| WorkOS AuthKit | B2B, Enterprise                              | Easy             |
| Auth0          | Complex requirements                         | Medium           |
| Convex Auth    | Self-hosted                                  | Medium           |
| Better Auth    | Full-featured, self-hosted, plugin ecosystem | Medium           |

## Step 2: Set Up Provider (Clerk Example)

### Install packages:

```bash
npm install @clerk/clerk-react
```

### Configure Clerk:

1. Create account at clerk.com
2. Create application
3. Get publishable key and JWT issuer domain

### Add environment variables:

```bash
# .env.local
VITE_CLERK_PUBLISHABLE_KEY=pk_test_...
CLERK_JWT_ISSUER_DOMAIN=https://your-domain.clerk.accounts.dev
```

## Step 3: Configure Convex Auth

Create `convex/auth.config.ts`:

```typescript
import type { AuthConfig } from "convex/server"

export default {
  providers: [
    {
      domain: process.env.CLERK_JWT_ISSUER_DOMAIN,
      applicationID: "convex",
    },
  ],
} satisfies AuthConfig
```

Set environment variable in Convex dashboard:

- Settings → Environment Variables
- Add `CLERK_JWT_ISSUER_DOMAIN`

## Step 4: Add Users Table

Update `convex/schema.ts`:

```typescript
export const userFields = {
  tokenId: v.string(), // From auth provider
  name: v.string(),
  email: v.string(),
  avatarUrl: v.optional(v.string()),
  role: v.union(v.literal("admin"), v.literal("user")),
}

export default defineSchema({
  users: defineTable(userFields)
    .index("by_tokenId", ["tokenId"])
    .index("by_email", ["email"]),
  // ... other tables
})
```

## Step 5: Create Auth Helpers

Create `convex/lib/auth.ts`:

```typescript
import { QueryCtx, MutationCtx } from "../_generated/server"
import { Doc } from "../_generated/dataModel"
import { ConvexError } from "convex/values"

export async function getCurrentUser(
  ctx: QueryCtx
): Promise<Doc<"users"> | null> {
  const identity = await ctx.auth.getUserIdentity()
  if (!identity) return null

  return ctx.db
    .query("users")
    .withIndex("by_tokenId", (q) => q.eq("tokenId", identity.tokenIdentifier))
    .unique()
}

export async function requireUser(ctx: QueryCtx): Promise<Doc<"users">> {
  const user = await getCurrentUser(ctx)
  if (!user) throw new ConvexError("Authentication required")
  return user
}

export async function getOrCreateUser(ctx: MutationCtx): Promise<Doc<"users">> {
  const identity = await ctx.auth.getUserIdentity()
  if (!identity) throw new ConvexError("Not authenticated")

  const existing = await ctx.db
    .query("users")
    .withIndex("by_tokenId", (q) => q.eq("tokenId", identity.tokenIdentifier))
    .unique()

  if (existing) return existing

  // Create new user
  const userId = await ctx.db.insert("users", {
    tokenId: identity.tokenIdentifier,
    name: identity.name ?? "Anonymous",
    email: identity.email ?? "",
    role: "user",
  })

  return (await ctx.db.get(userId))!
}
```

## Step 6: Create Custom Function Builders

Update `convex/functions.ts`:

```typescript
import {
  customQuery,
  customMutation,
} from "convex-helpers/server/customFunctions"
import {
  query as baseQuery,
  mutation as baseMutation,
} from "./_generated/server"
import { getCurrentUser, requireUser } from "./lib/auth"

// Query with optional user
export const query = customQuery(baseQuery, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    return { ctx: { ...ctx, user }, args: {} }
  },
})

// Mutation requiring authentication
export const mutation = customMutation(baseMutation, {
  args: {},
  input: async (ctx) => {
    const user = await requireUser(ctx)
    return { ctx: { ...ctx, user }, args: {} }
  },
})

// Admin-only mutation
export const adminMutation = customMutation(baseMutation, {
  args: {},
  input: async (ctx) => {
    const user = await requireUser(ctx)
    if (user.role !== "admin") {
      throw new ConvexError("Admin access required")
    }
    return { ctx: { ...ctx, user }, args: {} }
  },
})
```

## Step 7: Create User Sync Endpoint

```typescript
// convex/users.ts
import { mutation, query } from "./functions"
import { getOrCreateUser } from "./lib/auth"

// Called after login to ensure user exists
export const syncUser = mutation({
  args: {},
  handler: async (ctx) => {
    return getOrCreateUser(ctx)
  },
})

export const getMe = query({
  args: {},
  handler: async (ctx) => {
    return ctx.user
  },
})
```

## Step 8: Set Up Frontend (React + Clerk)

```typescript
// main.tsx
import { ClerkProvider, useAuth } from "@clerk/clerk-react";
import { ConvexProviderWithClerk } from "convex/react-clerk";
import { ConvexReactClient } from "convex/react";

const convex = new ConvexReactClient(import.meta.env.VITE_CONVEX_URL);

function App() {
  return (
    <ClerkProvider publishableKey={import.meta.env.VITE_CLERK_PUBLISHABLE_KEY}>
      <ConvexProviderWithClerk client={convex} useAuth={useAuth}>
        <Router />
      </ConvexProviderWithClerk>
    </ClerkProvider>
  );
}
```

## Step 9: Sync User After Login

```typescript
// components/AuthSync.tsx
import { useEffect } from "react"
import { useUser } from "@clerk/clerk-react"
import { useMutation } from "convex/react"
import { api } from "../convex/_generated/api"

export function AuthSync({ children }) {
  const { isSignedIn } = useUser()
  const syncUser = useMutation(api.users.syncUser)

  useEffect(() => {
    if (isSignedIn) {
      syncUser()
    }
  }, [isSignedIn, syncUser])

  return children
}
```

## Step 10: Verify Authentication

Test the setup:

1. Sign in through Clerk
2. Check users table in dashboard for new user
3. Call `api.users.getMe` - should return user
4. Call authenticated mutation - should work
5. Sign out and call mutation - should fail

---

## Alternative: Better Auth Setup

If you chose **Better Auth** in Step 1, follow these steps instead of Steps 2-10.

### BA Step 1: Install packages

```bash
npm install @convex-dev/better-auth better-auth
```

Pin `better-auth` to a specific version for stability:

```bash
npm install better-auth@1.4.9 --save-exact
```

Requires Convex `1.25.0` or later.

### BA Step 2: Register the component

Update `convex/convex.config.ts`:

```typescript
import { defineApp } from "convex/server"
import betterAuth from "@convex-dev/better-auth/convex.config"

const app = defineApp()
app.use(betterAuth)
export default app
```

For **local install** (full schema control, custom plugins, direct table access), create `convex/betterAuth/convex.config.ts`:

```typescript
import { defineComponent } from "convex/server"
const component = defineComponent("betterAuth")
export default component
```

Then import from the local path instead:

```typescript
import betterAuth from "./betterAuth/convex.config"
```

### BA Step 3: Configure Convex auth

Create `convex/auth.config.ts`:

```typescript
import { getAuthConfigProvider } from "@convex-dev/better-auth/auth-config"
import type { AuthConfig } from "convex/server"

export default {
  providers: [getAuthConfigProvider()],
} satisfies AuthConfig
```

### BA Step 4: Set environment variables

Generate a secret and set it in the Convex dashboard (Settings -> Environment Variables):

```bash
BETTER_AUTH_SECRET=<openssl rand -base64 32>
SITE_URL=http://localhost:3000
```

### BA Step 5: Create Better Auth instance

Create `convex/auth.ts`:

```typescript
import { createClient, type GenericCtx } from "@convex-dev/better-auth"
import { convex } from "@convex-dev/better-auth/plugins"
import type { BetterAuthOptions } from "better-auth"
import { betterAuth } from "better-auth/minimal"
import { components } from "./_generated/api"
import type { DataModel } from "./_generated/dataModel"
import authConfig from "./auth.config"

const siteUrl = process.env.SITE_URL ?? "http://localhost:3000"

// Create the component client
export const authComponent = createClient<DataModel>(components.betterAuth, {
  verbose: false,
})

// Export the getAuthUser query for client-side auth boundary
export const { getAuthUser } = authComponent.clientApi()

// Helper functions for use in other Convex functions
export const safeGetAuthUser = authComponent.safeGetAuthUser
export const getAuthUserOrThrow = authComponent.getAuthUser

// Auth options factory - separated for use by adapter
export const createAuthOptions = (ctx: GenericCtx<DataModel>) =>
  ({
    baseURL: siteUrl,
    trustedOrigins: [siteUrl],
    database: authComponent.adapter(ctx),
    emailAndPassword: { enabled: true },
    plugins: [convex({ authConfig })],
  }) satisfies BetterAuthOptions

// Create auth instance - called by registerRoutes
export const createAuth = (ctx: GenericCtx<DataModel>) =>
  betterAuth(createAuthOptions(ctx))
```

**Note**: Better Auth manages its own users table. You do NOT need to create a separate users table or user sync endpoint. Use `authComponent.getAuthUser(ctx)` or `authComponent.safeGetAuthUser(ctx)` to get the current user in your Convex functions.

### BA Step 6: Set up HTTP routes

Create or update `convex/http.ts`:

```typescript
import { httpRouter } from "convex/server"
import { authComponent, createAuth } from "./auth"

const http = httpRouter()
authComponent.registerRoutes(http, createAuth)

export default http
```

### BA Step 7: Create auth client

Create `lib/auth-client.ts`:

```typescript
import { createAuthClient } from "better-auth/react"
import { convexClient } from "@convex-dev/better-auth/client/plugins"

export const authClient = createAuthClient({
  plugins: [convexClient()],
})

export const { signIn, signUp, signOut, useSession } = authClient
```

### BA Step 8: Set up Convex provider

Replace your Convex provider with `ConvexBetterAuthProvider`:

```typescript
"use client";
import { ReactNode } from "react";
import { ConvexReactClient } from "convex/react";
import { ConvexBetterAuthProvider } from "@convex-dev/better-auth/react";
import { authClient } from "@/lib/auth-client";

const convex = new ConvexReactClient(process.env.NEXT_PUBLIC_CONVEX_URL!);

export function ConvexClientProvider({ children }: { children: ReactNode }) {
  return (
    <ConvexBetterAuthProvider client={convex} authClient={authClient}>
      {children}
    </ConvexBetterAuthProvider>
  );
}
```

### BA Step 9: Set up Next.js server utilities (optional, for SSR)

Create `lib/auth-server.ts`:

```typescript
import { convexBetterAuthNextJs } from "@convex-dev/better-auth/nextjs"

export const {
  handler, // API route handler for /api/auth/[...all]
  isAuthenticated, // Validates JWT, returns boolean
  getToken, // Extracts JWT from cookies for SSR hydration
  fetchAuthQuery, // Run Convex query with auth context on server
  fetchAuthMutation,
  fetchAuthAction,
} = convexBetterAuthNextJs({
  convexUrl: process.env.NEXT_PUBLIC_CONVEX_URL!,
  convexSiteUrl: process.env.NEXT_PUBLIC_CONVEX_SITE_URL!,
})
```

Mount the handler in `app/api/auth/[...all]/route.ts`:

```typescript
import { handler } from "@/lib/auth-server"
export const { GET, POST } = handler
```

### BA Step 10: Add auth boundary for protected routes

Create `lib/auth-client.tsx` (or extend the existing auth-client):

```typescript
import { AuthBoundary } from "@convex-dev/better-auth/react";
import { api } from "@convex/backend/convex/_generated/api";

export const ClientAuthBoundary = ({ children }: { children: React.ReactNode }) => {
  const router = useRouter();
  return (
    <AuthBoundary
      authClient={authClient}
      onUnauth={() => router.push("/sign-in")}
      getAuthUserFn={api.auth.getAuthUser}
      isAuthError={isAuthError}
    >
      {children}
    </AuthBoundary>
  );
};
```

### BA Step 11: Verify authentication

Test the setup:

1. Sign up through Better Auth (email/password or social)
2. Check the Better Auth user table in the Convex dashboard
3. Call `authComponent.getAuthUser(ctx)` in a function - should return the user
4. Call an authenticated mutation - should work
5. Sign out and call the mutation - should fail
6. Test `isAuthenticated()` in a server component layout

</process>

<success_criteria>
Authentication is complete when:

**Clerk / Auth0 / WorkOS / Convex Auth:**

- [ ] Auth provider configured with `satisfies AuthConfig`
- [ ] Users table exists with tokenId index
- [ ] Custom function builders enforce auth
- [ ] User syncs to database on login
- [ ] `ctx.user` available in all functions
- [ ] Unauthenticated calls to mutations fail
- [ ] Admin-only endpoints reject non-admins

**Better Auth:**

- [ ] `@convex-dev/better-auth` installed and component registered in `convex.config.ts`
- [ ] `auth.config.ts` uses `getAuthConfigProvider()` with `satisfies AuthConfig`
- [ ] `auth.ts` creates component client, auth options, and `createAuth` function
- [ ] HTTP routes registered via `authComponent.registerRoutes()`
- [ ] Client uses `ConvexBetterAuthProvider` with `authClient`
- [ ] `signIn`, `signUp`, `signOut`, `useSession` work from client
- [ ] `authComponent.getAuthUser(ctx)` returns user in Convex functions
- [ ] Unauthenticated calls to authenticated functions fail
- [ ] Server-side `isAuthenticated()` and `fetchAuthQuery()` work (Next.js)
      </success_criteria>
