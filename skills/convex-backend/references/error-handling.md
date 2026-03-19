<overview>
Convex provides `ConvexError` for application errors that should be shown to users, distinct from developer errors that indicate bugs. Proper error handling improves user experience and debugging.
</overview>

<error_types>
<application_vs_developer>
| Error Type | When to Use | Client Visibility |
|------------|-------------|-------------------|
| `ConvexError` | Expected failures (validation, auth, business rules) | Full message + data |
| `Error` / `throw` | Developer bugs, unexpected states | Generic "error occurred" in prod |
</application_vs_developer>

<convex_error_basics>

```typescript
import { ConvexError } from "convex/values"

// Simple string message
throw new ConvexError("User not found")

// Structured error data
throw new ConvexError({
  code: "USER_NOT_FOUND",
  message: "The requested user does not exist",
  userId: args.userId,
})

// With severity/metadata
throw new ConvexError({
  code: "RATE_LIMIT_EXCEEDED",
  message: "Too many requests",
  retryAfterMs: 60000,
})
```

</convex_error_basics>
</error_types>

<throwing_errors>
<validation_errors>
Throw for invalid input:

```typescript
export const createUser = mutation({
  args: { email: v.string(), age: v.number() },
  handler: async (ctx, { email, age }) => {
    // Validate business rules
    if (age < 13) {
      throw new ConvexError({
        code: "INVALID_AGE",
        message: "Users must be at least 13 years old",
      })
    }

    const existing = await ctx.db
      .query("users")
      .withIndex("by_email", (q) => q.eq("email", email))
      .unique()

    if (existing) {
      throw new ConvexError({
        code: "EMAIL_EXISTS",
        message: "A user with this email already exists",
      })
    }

    return ctx.db.insert("users", { email, age })
  },
})
```

</validation_errors>

<auth_errors>
Throw for authentication/authorization:

```typescript
export const deleteMessage = mutation({
  args: { messageId: v.id("messages") },
  handler: async (ctx, { messageId }) => {
    // Auth check
    if (!ctx.user) {
      throw new ConvexError({
        code: "UNAUTHENTICATED",
        message: "You must be logged in to delete messages",
      })
    }

    const message = await ctx.db.get(messageId)
    if (!message) {
      throw new ConvexError({
        code: "NOT_FOUND",
        message: "Message not found",
      })
    }

    // Authorization check
    if (message.authorId !== ctx.user._id) {
      throw new ConvexError({
        code: "FORBIDDEN",
        message: "You can only delete your own messages",
      })
    }

    await ctx.db.delete(messageId)
  },
})
```

</auth_errors>

<not_found_errors>
Throw for missing resources:

```typescript
async function getMessageOrThrow(ctx: QueryCtx, id: Id<"messages">) {
  const message = await ctx.db.get(id)
  if (!message) {
    throw new ConvexError({
      code: "NOT_FOUND",
      message: "Message not found",
      resourceType: "message",
      resourceId: id,
    })
  }
  return message
}
```

</not_found_errors>
</throwing_errors>

<handling_errors_client>
<react_try_catch>
Handle errors from mutations:

```typescript
import { ConvexError } from "convex/values";
import { useMutation } from "convex/react";
import { api } from "../convex/_generated/api";

function CreateUserForm() {
  const createUser = useMutation(api.users.create);

  const handleSubmit = async (formData: FormData) => {
    try {
      await createUser({
        email: formData.get("email") as string,
        age: Number(formData.get("age")),
      });
    } catch (error) {
      if (error instanceof ConvexError) {
        // Application error - show to user
        const data = error.data as { code: string; message: string };

        if (data.code === "EMAIL_EXISTS") {
          setError("email", { message: "This email is already registered" });
        } else if (data.code === "INVALID_AGE") {
          setError("age", { message: data.message });
        } else {
          toast.error(data.message);
        }
      } else {
        // Developer error - generic message
        toast.error("Something went wrong. Please try again.");
        console.error(error);
      }
    }
  };

  return <form onSubmit={handleSubmit}>...</form>;
}
```

</react_try_catch>

<error_boundary>
Use Error Boundaries for query errors:

```typescript
import { ErrorBoundary } from "react-error-boundary";

function ErrorFallback({ error }: { error: Error }) {
  return (
    <div role="alert">
      <h2>Something went wrong</h2>
      <pre>{error.message}</pre>
    </div>
  );
}

function App() {
  return (
    <ErrorBoundary FallbackComponent={ErrorFallback}>
      <ConvexProvider client={convex}>
        <MainApp />
      </ConvexProvider>
    </ErrorBoundary>
  );
}
```

</error_boundary>
</handling_errors_client>

<error_helpers>
<reusable_error_factory>
Create consistent error factories:

```typescript
// lib/errors.ts
import { ConvexError } from "convex/values"

export type ErrorCode =
  | "NOT_FOUND"
  | "UNAUTHENTICATED"
  | "FORBIDDEN"
  | "VALIDATION_ERROR"
  | "RATE_LIMITED"
  | "CONFLICT"

interface AppError {
  code: ErrorCode
  message: string
  [key: string]: unknown
}

export function notFound(resource: string, id?: string): never {
  throw new ConvexError({
    code: "NOT_FOUND",
    message: `${resource} not found`,
    ...(id && { resourceId: id }),
  } as AppError)
}

export function unauthorized(message = "You must be logged in"): never {
  throw new ConvexError({
    code: "UNAUTHENTICATED",
    message,
  } as AppError)
}

export function forbidden(message = "You don't have permission"): never {
  throw new ConvexError({
    code: "FORBIDDEN",
    message,
  } as AppError)
}

export function validationError(field: string, message: string): never {
  throw new ConvexError({
    code: "VALIDATION_ERROR",
    message,
    field,
  } as AppError)
}

// Usage
const user = await ctx.db.get(userId)
if (!user) notFound("User", userId)
```

</reusable_error_factory>

<assert_helpers>
Create assertion helpers:

```typescript
export function assertAuthenticated(
  user: Doc<"users"> | null
): asserts user is Doc<"users"> {
  if (!user) unauthorized()
}

export function assertFound<T>(
  value: T | null,
  resource: string
): asserts value is T {
  if (!value) notFound(resource)
}

export function assertOwner(
  doc: { authorId: Id<"users"> },
  user: Doc<"users">
) {
  if (doc.authorId !== user._id) {
    forbidden("You can only modify your own content")
  }
}

// Usage
export const update = mutation({
  args: { id: v.id("messages"), body: v.string() },
  handler: async (ctx, { id, body }) => {
    assertAuthenticated(ctx.user)

    const message = await ctx.db.get(id)
    assertFound(message, "Message")
    assertOwner(message, ctx.user)

    await ctx.db.patch(id, { body })
  },
})
```

</assert_helpers>
</error_helpers>

<transaction_errors>
<automatic_rollback>
Mutations automatically rollback on errors:

```typescript
export const transferFunds = mutation({
  args: { from: v.id("accounts"), to: v.id("accounts"), amount: v.number() },
  handler: async (ctx, { from, to, amount }) => {
    const fromAccount = await ctx.db.get(from)
    const toAccount = await ctx.db.get(to)

    if (!fromAccount || !toAccount) {
      throw new ConvexError("Account not found")
    }

    if (fromAccount.balance < amount) {
      throw new ConvexError("Insufficient funds")
      // Nothing is saved - transaction rolled back
    }

    // Both happen atomically or neither does
    await ctx.db.patch(from, { balance: fromAccount.balance - amount })
    await ctx.db.patch(to, { balance: toAccount.balance + amount })
  },
})
```

</automatic_rollback>
</transaction_errors>

<action_errors>
<action_error_handling>
Actions don't automatically retry - handle errors explicitly:

```typescript
export const processPayment = action({
  args: { orderId: v.id("orders"), amount: v.number() },
  handler: async (ctx, { orderId, amount }) => {
    try {
      const result = await stripe.charges.create({ amount })

      await ctx.runMutation(internal.orders.markPaid, {
        orderId,
        chargeId: result.id,
      })

      return { success: true, chargeId: result.id }
    } catch (error) {
      // Log for debugging
      console.error("Payment failed:", error)

      // Mark order as failed
      await ctx.runMutation(internal.orders.markFailed, {
        orderId,
        error: error instanceof Error ? error.message : "Unknown error",
      })

      // Throw user-friendly error
      throw new ConvexError({
        code: "PAYMENT_FAILED",
        message: "Payment could not be processed. Please try again.",
      })
    }
  },
})
```

</action_error_handling>
</action_errors>

<best_practices>
**DO:**

- Use `ConvexError` for user-facing errors
- Include error codes for client-side handling
- Create reusable error factories/helpers
- Log detailed errors server-side, show generic messages client-side
- Validate early and throw specific errors

**DON'T:**

- Expose internal error details in production
- Use generic `Error` for expected failures
- Forget to handle errors on the client
- Let promises float without error handling
  </best_practices>
