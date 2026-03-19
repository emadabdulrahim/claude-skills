# Workflow: Write Tests for Convex Functions

<required_reading>
**Read these reference files NOW:**

1. references/functions.md
2. references/code-organization.md
   </required_reading>

<process>
## Step 1: Install Testing Dependencies

```bash
npm install --save-dev convex-test vitest @edge-runtime/vm
```

## Step 2: Configure Vitest

Create `vitest.config.ts`:

```typescript
import { defineConfig } from "vitest/config"

export default defineConfig({
  test: {
    environment: "edge-runtime",
  },
})
```

## Step 3: Create Test File

Create `convex/__tests__/messages.test.ts`:

```typescript
import { convexTest } from "convex-test"
import { expect, test, describe } from "vitest"
import { api, internal } from "../_generated/api"
import schema from "../schema"

// IMPORTANT: In monorepos where convex/ isn't a sibling of node_modules,
// you must provide a modules glob so convex-test can find your function files.
const modules = import.meta.glob("../**/*.ts")

describe("messages", () => {
  test("can send a message", async () => {
    const t = convexTest(schema, modules)

    // Create test user
    const userId = await t.run(async (ctx) => {
      return ctx.db.insert("users", {
        tokenId: "test-token",
        name: "Test User",
        email: "test@example.com",
        role: "user",
      })
    })

    // Create test channel
    const channelId = await t.run(async (ctx) => {
      return ctx.db.insert("channels", {
        name: "General",
        createdBy: userId,
      })
    })

    // Test the mutation
    const messageId = await t.mutation(api.messages.send, {
      channelId,
      body: "Hello, world!",
    })

    expect(messageId).toBeDefined()

    // Verify message was created
    const message = await t.run(async (ctx) => {
      return ctx.db.get("messages", messageId)
    })

    expect(message?.body).toBe("Hello, world!")
    expect(message?.channelId).toBe(channelId)
  })

  test("can list messages in a channel", async () => {
    const t = convexTest(schema, modules)

    // Setup test data
    const { userId, channelId } = await t.run(async (ctx) => {
      const userId = await ctx.db.insert("users", {
        tokenId: "test-token",
        name: "Test User",
        email: "test@example.com",
        role: "user",
      })
      const channelId = await ctx.db.insert("channels", {
        name: "General",
        createdBy: userId,
      })
      await ctx.db.insert("messages", {
        channelId,
        body: "Message 1",
        authorId: userId,
      })
      await ctx.db.insert("messages", {
        channelId,
        body: "Message 2",
        authorId: userId,
      })
      return { userId, channelId }
    })

    // Test the query
    const messages = await t.query(api.messages.list, { channelId })

    expect(messages).toHaveLength(2)
  })
})
```

> **Monorepo note:** If your test file is in `convex/__tests__/`, use
> `import.meta.glob("../**/*.ts")` to point one level up to the `convex/`
> directory. If the test file is directly in `convex/`, use
> `import.meta.glob("./**/*.ts")`. The glob must resolve to all your Convex
> function files.

## Step 4: Test with Authentication

```typescript
import { convexTest } from "convex-test"

const modules = import.meta.glob("../**/*.ts")

test("authenticated mutation works", async () => {
  const t = convexTest(schema, modules)

  // Create user and authenticate
  const userId = await t.run(async (ctx) => {
    return ctx.db.insert("users", {
      tokenId: "user-123",
      name: "Auth User",
      email: "auth@example.com",
      role: "user",
    })
  })

  // Run with authenticated identity
  const asUser = t.withIdentity({
    tokenIdentifier: "user-123",
    subject: "user-123",
  })

  const result = await asUser.mutation(api.users.updateProfile, {
    name: "New Name",
  })

  expect(result).toBeDefined()
})

test("unauthenticated mutation fails", async () => {
  const t = convexTest(schema, modules)

  await expect(
    t.mutation(api.users.updateProfile, { name: "New Name" })
  ).rejects.toThrow("Authentication required")
})
```

## Step 5: Test Internal Functions

```typescript
const modules = import.meta.glob("../**/*.ts")

test("internal function works", async () => {
  const t = convexTest(schema, modules);

  // Setup data
  const userId = await t.run(async (ctx) => {
    return ctx.db.insert("users", { ... });
  });

  // Call internal function
  const result = await t.mutation(internal.users.updateRole, {
    userId,
    role: "admin",
  });

  // Verify
  const user = await t.run(async (ctx) => ctx.db.get("users", userId));
  expect(user?.role).toBe("admin");
});
```

## Step 6: Test Actions

```typescript
import { vi } from "vitest"

const modules = import.meta.glob("../**/*.ts")

test("action calls external API", async () => {
  const t = convexTest(schema, modules)

  // Mock fetch
  vi.stubGlobal(
    "fetch",
    vi.fn().mockResolvedValue({
      ok: true,
      json: () => Promise.resolve({ success: true }),
    })
  )

  const result = await t.action(api.external.callApi, {
    endpoint: "/test",
  })

  expect(result.success).toBe(true)
  expect(fetch).toHaveBeenCalled()

  vi.unstubAllGlobals()
})
```

## Step 7: Test Scheduled Functions

Use `vi.useFakeTimers()` to control time and advance past scheduled delays:

```typescript
import { convexTest } from "convex-test"
import { expect, test, vi } from "vitest"
import { api } from "../_generated/api"
import schema from "../schema"

const modules = import.meta.glob("../**/*.ts")

test("mutation schedules a delayed action", async () => {
  vi.useFakeTimers()

  const t = convexTest(schema, modules)

  // Run mutation that schedules a function with a delay
  const scheduledId = await t.mutation(api.orders.create, {
    items: ["item1"],
  })

  // Advance time past the scheduled delay
  vi.advanceTimersByTime(10000)

  // Wait for the in-progress scheduled function to finish
  await t.finishInProgressScheduledFunctions()

  // Verify the scheduled function succeeded
  const status = await t.run(async (ctx) => {
    return ctx.db.system.get("_scheduled_functions", scheduledId)
  })
  expect(status).toMatchObject({ state: { kind: "success" } })

  // Verify side effects
  const orders = await t.run(async (ctx) => {
    return ctx.db.query("orders").collect()
  })
  expect(orders[0].status).toBe("processed")

  vi.useRealTimers()
})

test("chained scheduled functions all complete", async () => {
  vi.useFakeTimers()

  const t = convexTest(schema, modules)

  // Run a function that schedules another function (which may schedule more)
  await t.mutation(api.orders.createAndProcess, {
    items: ["item1"],
  })

  // finishAllScheduledFunctions repeatedly advances time and waits
  // for all chained scheduled functions to complete
  await t.finishAllScheduledFunctions(vi.runAllTimers)

  // Assert final state
  const orders = await t.run(async (ctx) => {
    return ctx.db.query("orders").collect()
  })
  expect(orders[0].status).toBe("completed")

  vi.useRealTimers()
})
```

## Step 8: Test Error Cases

```typescript
const modules = import.meta.glob("../**/*.ts")

test("returns error for invalid input", async () => {
  const t = convexTest(schema, modules);

  await expect(
    t.mutation(api.messages.send, {
      channelId: "invalid" as any,
      body: "",
    })
  ).rejects.toThrow();
});

test("returns error for unauthorized access", async () => {
  const t = convexTest(schema, modules);

  // Create message owned by another user
  const { messageId } = await t.run(async (ctx) => {
    const ownerId = await ctx.db.insert("users", { ... });
    const messageId = await ctx.db.insert("messages", {
      authorId: ownerId,
      body: "Private",
    });
    return { messageId };
  });

  // Try to delete as different user
  const asOtherUser = t.withIdentity({ tokenIdentifier: "other-user" });

  await expect(
    asOtherUser.mutation(api.messages.delete, { id: messageId })
  ).rejects.toThrow("Not authorized");
});
```

## Step 9: Test with Convex Components

If your backend uses Convex Components (e.g., `@convex-dev/r2`, `@convex-dev/migrations`),
set up the test the same way -- the `modules` glob ensures component function files
are discoverable:

```typescript
import { convexTest } from "convex-test"
import { expect, test } from "vitest"
import schema from "../schema"

const modules = import.meta.glob("../**/*.ts")

function initConvexTest() {
  const t = convexTest(schema, modules)
  return t
}

test("test with component", async () => {
  const t = initConvexTest()

  // Test like you would normally -- component functions are available
  await t.run(async (ctx) => {
    await ctx.db.insert("myTable", { name: "test" })
  })
})
```

> **Note:** Component internals run in the same test environment. If your
> component registers scheduled functions or triggers, they follow the same
> `vi.useFakeTimers()` + `finishAllScheduledFunctions` pattern from Step 7.

## Step 10: Run Tests

```bash
# Run all tests
npm test

# Run specific file
npm test convex/__tests__/messages.test.ts

# Watch mode
npm test -- --watch
```

## Step 11: Add to CI

```yaml
# .github/workflows/test.yml
name: Test
on: [push, pull_request]
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 20
      - run: npm ci
      - run: npm test
```

</process>

<success_criteria>
Testing is complete when:

- [ ] Vitest, convex-test, and @edge-runtime/vm installed
- [ ] Test file created for each feature
- [ ] Tests cover success and error cases
- [ ] Authentication tested
- [ ] Scheduled functions tested (with vi.useFakeTimers)
- [ ] Component interactions tested (if applicable)
- [ ] CI pipeline runs tests
- [ ] All tests pass
      </success_criteria>
