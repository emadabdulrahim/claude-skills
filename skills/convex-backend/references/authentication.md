<overview>
Convex authentication uses OpenID Connect (OAuth-based) ID tokens as JWTs. You can integrate third-party providers (Clerk, Auth0, WorkOS) or use Convex Auth for self-hosted authentication.
</overview>

<auth_providers>
<supported_providers>
| Provider | Best For | Notes |
|----------|----------|-------|
| **Clerk** | Next.js, React Native | Deep integration, easiest setup |
| **WorkOS AuthKit** | B2B/Enterprise | Free up to 1M users, SSO built-in |
| **Auth0** | Mature apps | Extensive features, larger learning curve |
| **Convex Auth** | Self-hosted | Pre-1.0, production-viable, runs entirely in Convex |
| **Better Auth** | Full-featured, self-hosted | Via `@convex-dev/better-auth` component; email/password, social, plugins |
| **Custom OIDC** | Any provider | Any OpenID Connect compatible |
| **Custom JWT** | Non-OIDC providers | Via `type: "customJwt"` in auth config |
</supported_providers>

<clerk_setup>
Most common setup with Clerk:

```typescript
// convex/auth.config.ts
import type { AuthConfig } from "convex/server";

export default {
  providers: [
    {
      domain: process.env.CLERK_JWT_ISSUER_DOMAIN,
      applicationID: "convex",
    },
  ],
} satisfies AuthConfig;

// Frontend setup (React)
import { ClerkProvider, useAuth } from "@clerk/clerk-react";
import { ConvexProviderWithClerk } from "convex/react-clerk";
import { ConvexReactClient } from "convex/react";

const convex = new ConvexReactClient(process.env.CONVEX_URL!);

function App() {
  return (
    <ClerkProvider publishableKey={process.env.CLERK_PUBLISHABLE_KEY!}>
      <ConvexProviderWithClerk client={convex} useAuth={useAuth}>
        <YourApp />
      </ConvexProviderWithClerk>
    </ClerkProvider>
  );
}
```

</clerk_setup>

<custom_jwt_provider>
For authentication services that issue JWTs without full OIDC support, use `type: "customJwt"`:

```typescript
// convex/auth.config.ts
import type { AuthConfig } from "convex/server"

export default {
  providers: [
    {
      type: "customJwt",
      applicationID: "your-application-id", // Verifies JWT `aud` claim (recommended)
      issuer: "https://your.issuer.url.com", // Must match JWT `iss` field exactly
      jwks: "https://your.issuer.url.com/.well-known/jwks.json", // JWKS endpoint or data URI
      algorithm: "RS256", // "RS256" or "ES256"
    },
  ],
} satisfies AuthConfig
```

**Required JWT fields**: header (`kid`, `alg`, `typ`), payload (`sub`, `iss`, `exp`). An `iat` field is expected by Convex clients for token refreshing.

**Security warning**: Omitting `applicationID` means the `aud` claim is not verified. This is insecure if the issuer URL is shared across multiple services, as a JWT intended for another service could be used to impersonate users in yours.

Custom claims in the JWT are accessible via `ctx.auth.getUserIdentity()` using dot notation: `authInfo["properties.id"]`, `authInfo["properties.favoriteColor"]`.
</custom_jwt_provider>

<better_auth_setup>
Better Auth via `@convex-dev/better-auth` provides full-featured, self-hosted authentication running entirely in Convex. It supports email/password, social providers, plugins, and admin roles.

### Install packages:

```bash
npm install @convex-dev/better-auth better-auth
```

### Register component in `convex/convex.config.ts`:

```typescript
import { defineApp } from "convex/server"
import betterAuth from "@convex-dev/better-auth/convex.config"

const app = defineApp()
app.use(betterAuth)
export default app
```

For local install (full schema control, plugin support), create `convex/betterAuth/convex.config.ts`:

```typescript
import { defineComponent } from "convex/server"
const component = defineComponent("betterAuth")
export default component
```

Then import from the local path instead:

```typescript
import betterAuth from "./betterAuth/convex.config"
```

### Configure auth provider in `convex/auth.config.ts`:

```typescript
import { getAuthConfigProvider } from "@convex-dev/better-auth/auth-config"
import type { AuthConfig } from "convex/server"

export default {
  providers: [getAuthConfigProvider()],
} satisfies AuthConfig
```

### Create Better Auth instance in `convex/auth.ts`:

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

// Auth options factory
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

### Set up HTTP routes in `convex/http.ts`:

```typescript
import { httpRouter } from "convex/server"
import { authComponent, createAuth } from "./auth"

const http = httpRouter()
authComponent.registerRoutes(http, createAuth)

export default http
```

### Environment variables (set in Convex dashboard):

```bash
BETTER_AUTH_SECRET=<openssl rand -base64 32>
SITE_URL=http://localhost:3000        # Your app URL
```

### Client-side setup (`lib/auth-client.ts`):

```typescript
import { createAuthClient } from "better-auth/react"
import { convexClient } from "@convex-dev/better-auth/client/plugins"

export const authClient = createAuthClient({
  plugins: [convexClient()],
})

export const { signIn, signUp, signOut, useSession } = authClient
```

### Convex provider (`ConvexClientProvider.tsx`):

```typescript
"use client";
import { ConvexReactClient } from "convex/react";
import { ConvexBetterAuthProvider } from "@convex-dev/better-auth/react";
import { authClient } from "@/lib/auth-client";

const convex = new ConvexReactClient(process.env.NEXT_PUBLIC_CONVEX_URL!);

export function ConvexClientProvider({ children }: { children: React.ReactNode }) {
  return (
    <ConvexBetterAuthProvider client={convex} authClient={authClient}>
      {children}
    </ConvexBetterAuthProvider>
  );
}
```

### Next.js server-side utilities (`lib/auth-server.ts`):

```typescript
import { convexBetterAuthNextJs } from "@convex-dev/better-auth/nextjs"

export const {
  handler, // API route handler for /api/auth/[...all]
  isAuthenticated, // Validates JWT, returns boolean
  getToken, // Extracts JWT from cookies for SSR hydration
  fetchAuthQuery, // Run Convex query with auth context on server
} = convexBetterAuthNextJs({
  convexUrl: process.env.NEXT_PUBLIC_CONVEX_URL!,
  convexSiteUrl: process.env.NEXT_PUBLIC_CONVEX_SITE_URL!,
})
```

### Auth boundary for protected routes:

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

</better_auth_setup>
</auth_providers>

<accessing_user_identity>
<get_user_identity>
In any function, access the authenticated user:

```typescript
export const getMe = query({
  handler: async (ctx) => {
    const identity = await ctx.auth.getUserIdentity()

    if (!identity) {
      return null // Not authenticated
    }

    // Identity properties from JWT
    identity.subject // Unique user ID from provider
    identity.tokenIdentifier // Full token identifier
    identity.name // Display name (if provided)
    identity.email // Email (if provided)
    identity.pictureUrl // Avatar URL (if provided)

    return identity
  },
})
```

</get_user_identity>

<user_table_pattern>
Create a users table linked to auth identity:

```typescript
// schema.ts
export default defineSchema({
  users: defineTable({
    tokenIdentifier: v.string(), // Links to auth provider
    name: v.string(),
    email: v.string(),
    role: v.union(v.literal("admin"), v.literal("user")),
  }).index("by_token", ["tokenIdentifier"]),
})

// lib/auth.ts
export async function getCurrentUser(
  ctx: QueryCtx
): Promise<Doc<"users"> | null> {
  const identity = await ctx.auth.getUserIdentity()
  if (!identity) return null

  return ctx.db
    .query("users")
    .withIndex("by_token", (q) =>
      q.eq("tokenIdentifier", identity.tokenIdentifier)
    )
    .unique()
}

export async function getOrCreateUser(ctx: MutationCtx): Promise<Doc<"users">> {
  const identity = await ctx.auth.getUserIdentity()
  if (!identity) throw new ConvexError("Not authenticated")

  const existing = await ctx.db
    .query("users")
    .withIndex("by_token", (q) =>
      q.eq("tokenIdentifier", identity.tokenIdentifier)
    )
    .unique()

  if (existing) return existing

  const userId = await ctx.db.insert("users", {
    tokenIdentifier: identity.tokenIdentifier,
    name: identity.name ?? "Anonymous",
    email: identity.email ?? "",
    role: "user",
  })

  return (await ctx.db.get(userId))!
}
```

</user_table_pattern>
</accessing_user_identity>

<custom_auth_builders>
<authenticated_builders>
Create custom function builders that require auth:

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
import { getCurrentUser } from "./lib/auth"

// Query that adds user to context (allows unauthenticated)
export const query = customQuery(baseQuery, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    return { ctx: { ...ctx, user }, args: {} }
  },
})

// Mutation that requires authentication
export const mutation = customMutation(baseMutation, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    if (!user) throw new ConvexError("Authentication required")
    return { ctx: { ...ctx, user }, args: {} }
  },
})

// Usage in endpoints
export const listMyMessages = query({
  handler: async (ctx) => {
    if (!ctx.user) return []
    return ctx.db
      .query("messages")
      .withIndex("by_author", (q) => q.eq("authorId", ctx.user._id))
      .collect()
  },
})
```

</authenticated_builders>

<role_based_builders>

```typescript
export const adminMutation = customMutation(baseMutation, {
  args: {},
  input: async (ctx) => {
    const user = await getCurrentUser(ctx)
    if (!user) throw new ConvexError("Authentication required")
    if (user.role !== "admin") throw new ConvexError("Admin access required")
    return { ctx: { ...ctx, user }, args: {} }
  },
})
```

</role_based_builders>
</custom_auth_builders>

<authorization_patterns>
<resource_ownership>
Check if user owns the resource:

```typescript
export const deleteMessage = mutation({
  args: { messageId: v.id("messages") },
  handler: async (ctx, { messageId }) => {
    const message = await ctx.db.get(messageId)
    if (!message) throw new ConvexError("Message not found")

    // Check ownership
    if (message.authorId !== ctx.user._id) {
      throw new ConvexError("You can only delete your own messages")
    }

    await ctx.db.delete(messageId)
  },
})
```

</resource_ownership>

<membership_checks>
Check membership in groups/channels:

```typescript
export const sendMessage = mutation({
  args: { channelId: v.id("channels"), body: v.string() },
  handler: async (ctx, { channelId, body }) => {
    // Check channel membership
    const membership = await ctx.db
      .query("memberships")
      .withIndex("by_user_channel", (q) =>
        q.eq("userId", ctx.user._id).eq("channelId", channelId)
      )
      .unique()

    if (!membership) {
      throw new ConvexError("You are not a member of this channel")
    }

    await ctx.db.insert("messages", {
      channelId,
      body,
      authorId: ctx.user._id,
    })
  },
})
```

</membership_checks>

<row_level_security>
Use RLS for automatic access control:

```typescript
import {
  wrapDatabaseReader,
  wrapDatabaseWriter,
} from "convex-helpers/server/rowLevelSecurity"

const rlsRules = {
  messages: {
    read: async ({ user, db }, message) => {
      // Can read if member of channel
      const membership = await db
        .query("memberships")
        .withIndex("by_user_channel", (q) =>
          q.eq("userId", user._id).eq("channelId", message.channelId)
        )
        .unique()
      return !!membership
    },
    insert: async ({ user, db }, message) => {
      // Can insert if member of channel
      const membership = await db
        .query("memberships")
        .withIndex("by_user_channel", (q) =>
          q.eq("userId", user._id).eq("channelId", message.channelId)
        )
        .unique()
      return !!membership
    },
    modify: async ({ user }, message) => {
      // Can modify own messages
      return message.authorId === user._id
    },
  },
}
```

</row_level_security>
</authorization_patterns>

<security_best_practices>
**DO:**

- Always validate `ctx.auth.getUserIdentity()` in public functions
- Use `v.id("tableName")` for ID arguments (validates table type)
- Create granular functions (`deleteMessage`) instead of generic (`updateAny`)
- Store user role/permissions in database, not just JWT claims
- Use internal functions for sensitive operations

**DON'T:**

- Trust client-provided user IDs for authorization
- Use spoofable identifiers (email, username) for access control
- Skip auth checks assuming "the UI won't allow it"
- Put sensitive data in JWT claims (they're visible to clients)
  </security_best_practices>
