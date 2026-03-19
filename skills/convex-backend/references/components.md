# Convex Components

<components_overview>
Convex Components are composable extensions that add features to your backend. Each component has its own isolated schema, functions, and data.

## Registration

Register components in `convex/convex.config.ts`:

```typescript
import { defineApp } from "convex/server"
import betterAuth from "@convex-dev/better-auth/convex.config"
import aggregate from "@convex-dev/aggregate/convex.config"
import presence from "@convex-dev/presence/convex.config"
import r2 from "@convex-dev/r2/convex.config"
import migrations from "@convex-dev/migrations/convex.config"

const app = defineApp()
app.use(betterAuth)
app.use(aggregate)
app.use(aggregate, { name: "aggregate2" }) // Multiple instances
app.use(presence)
app.use(r2)
app.use(migrations)
export default app
```

## Using Components

Access component APIs via the generated `components` object:

```typescript
import { components } from "./_generated/api"

// Initialize component clients
const authClient = createClient(components.betterAuth, { ... })
const aggregate = new Aggregate(components.aggregate)
const presence = new Presence(components.presence)
```

## Key Concepts

- **Isolation**: Each component has its own schema and data — it cannot access your app's tables directly
- **Environment variables**: Components cannot access `process.env` — pass values as constructor arguments
- **Multiple instances**: Use `app.use(component, { name: "customName" })` for multiple instances
- **Component sandboxing**: Component functions run in isolation from your app's functions
  </components_overview>
