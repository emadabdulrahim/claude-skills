# Workflow: Add Scheduled Functions

<required_reading>
**Read these reference files NOW:**

1. references/functions.md
2. references/best-practices.md
   </required_reading>

<process>
## Step 1: Understand Scheduling Options

| Method                 | Use Case                              |
| ---------------------- | ------------------------------------- |
| `runAfter(ms)`         | Delay execution by milliseconds       |
| `runAt(timestamp)`     | Execute at specific time (ms or Date) |
| `scheduler.cancel(id)` | Cancel a pending scheduled job        |
| Cron jobs              | Recurring schedules                   |

## Step 2: Schedule from Mutations

### Immediate async task (runAfter 0):

```typescript
export const createOrder = mutation({
  args: { items: v.array(v.id("products")) },
  handler: async (ctx, { items }) => {
    // Create order immediately
    const orderId = await ctx.db.insert("orders", {
      items,
      userId: ctx.user._id,
      status: "pending",
    })

    // Schedule payment processing (runs async)
    // runAfter returns Id<"_scheduled_functions"> for tracking/canceling
    const scheduledId = await ctx.scheduler.runAfter(
      0,
      internal.payments.processOrder,
      {
        orderId,
      }
    )

    return orderId
  },
})
```

### Delayed task:

```typescript
export const scheduleReminder = mutation({
  args: { taskId: v.id("tasks"), delayMs: v.number() },
  handler: async (ctx, { taskId, delayMs }) => {
    await ctx.scheduler.runAfter(delayMs, internal.notifications.sendReminder, {
      taskId,
      userId: ctx.user._id,
    })
  },
})
```

### Scheduled at specific time:

```typescript
export const scheduleForLater = mutation({
  args: { taskId: v.id("tasks"), scheduledAt: v.number() },
  handler: async (ctx, { taskId, scheduledAt }) => {
    // runAt accepts a timestamp (ms since epoch) or a Date object
    const scheduledId = await ctx.scheduler.runAt(
      scheduledAt,
      internal.tasks.execute,
      {
        taskId,
      }
    )
    // Store scheduledId to allow cancellation later
    await ctx.db.patch(taskId, { scheduledId })
  },
})
```

## Step 3: Create Internal Handlers

Scheduled functions should be internal:

```typescript
// convex/notifications.ts
import { internalMutation, internalAction } from "./_generated/server"
import { v } from "convex/values"

export const sendReminder = internalAction({
  args: { taskId: v.id("tasks"), userId: v.id("users") },
  handler: async (ctx, { taskId, userId }) => {
    // Get task details
    const task = await ctx.runQuery(internal.tasks.get, { id: taskId })
    const user = await ctx.runQuery(internal.users.get, { id: userId })

    // Send notification via external service
    await sendEmail({
      to: user.email,
      subject: `Reminder: ${task.title}`,
      body: `Don't forget: ${task.description}`,
    })

    // Record that reminder was sent
    await ctx.runMutation(internal.tasks.markReminderSent, { taskId })
  },
})
```

## Step 4: Set Up Cron Jobs

Create `convex/crons.ts`:

```typescript
import { cronJobs } from "convex/server"
import { internal } from "./_generated/api"

const crons = cronJobs()

// --- Interval-based (seconds, minutes, or hours) ---
// First run occurs when cron is first deployed. Supports seconds-level granularity.
crons.interval(
  "cleanup expired sessions",
  { hours: 1 },
  internal.sessions.cleanupExpired
)

// --- Hourly ---
// Schedule: { minuteUTC: 0-59 }
crons.hourly(
  "check pending payments",
  { minuteUTC: 0 }, // top of every hour
  internal.payments.checkPending
)

// --- Daily ---
// Schedule: { hourUTC: 0-23, minuteUTC: 0-59 }
crons.daily(
  "send daily digest",
  { hourUTC: 0, minuteUTC: 0 }, // midnight UTC
  internal.digests.sendDaily
)

// --- Weekly ---
// Schedule: { dayOfWeek: "sunday"|"monday"|...|"saturday", hourUTC, minuteUTC }
crons.weekly(
  "send weekly report",
  { dayOfWeek: "monday", hourUTC: 9, minuteUTC: 0 },
  internal.reports.sendWeekly
)

// --- Monthly ---
// Schedule: { day: 1-31, hourUTC, minuteUTC }
// Note: days > 28 won't run every month (e.g. day 31 skips Feb, Apr, Jun, Sep, Nov)
crons.monthly(
  "send monthly invoice",
  { day: 1, hourUTC: 16, minuteUTC: 0 }, // 1st of each month at 4pm UTC
  internal.billing.sendMonthlyInvoice
)

// --- Passing arguments to cron handlers ---
// All cron methods accept an optional args object as the last parameter.
crons.monthly(
  "payment reminder",
  { day: 1, hourUTC: 16, minuteUTC: 0 },
  internal.payments.sendPaymentEmail,
  { email: "billing@example.com" } // args passed to the handler
)

// --- Cron expression (standard 5-field unix cron syntax) ---
//  ┌─ minute (0-59)
//  │ ┌─ hour (0-23)
//  │ │ ┌─ day of month (1-31)
//  │ │ │ ┌─ month (1-12)
//  │ │ │ │ ┌─ day of week (0-6, Sunday=0)
//  "* * * * *"
crons.cron(
  "check pending tasks",
  "*/15 * * * *", // every 15 minutes
  internal.tasks.checkPending
)

// Cron expression with args
crons.cron(
  "nightly cleanup",
  "0 3 * * *", // 3am UTC daily
  internal.cleanup.run,
  { maxAge: 30 } // args passed to the handler
)

export default crons
```

## Step 5: Create Cron Handlers

Handlers without args:

```typescript
// convex/sessions.ts
export const cleanupExpired = internalMutation({
  handler: async (ctx) => {
    const cutoff = Date.now() - 24 * 60 * 60 * 1000 // 24 hours ago

    const expired = await ctx.db
      .query("sessions")
      .withIndex("by_lastActive")
      .filter((q) => q.lt(q.field("lastActive"), cutoff))
      .take(100)

    for (const session of expired) {
      await ctx.db.delete(session._id)
    }

    console.log(`Cleaned up ${expired.length} expired sessions`)
  },
})
```

Handlers with args (must declare matching `args` validator):

```typescript
// convex/payments.ts
export const sendPaymentEmail = internalAction({
  args: { email: v.string() },
  handler: async (ctx, { email }) => {
    // email is passed from the cron job definition
    await sendEmail({ to: email, subject: "Payment Reminder" })
  },
})

// convex/cleanup.ts
export const run = internalMutation({
  args: { maxAge: v.number() },
  handler: async (ctx, { maxAge }) => {
    const cutoff = Date.now() - maxAge * 24 * 60 * 60 * 1000
    // ... cleanup logic using maxAge
  },
})
```

## Step 6: Track Scheduled Jobs

Query the system table to see scheduled functions:

```typescript
export const listScheduled = query({
  handler: async (ctx) => {
    // System table for scheduled functions
    return ctx.db.system.query("_scheduled_functions").collect()
  },
})
```

Status values: `"pending"`, `"inProgress"`, `"success"`, `"failed"`, `"canceled"`

## Step 7: Cancel Scheduled Jobs

```typescript
export const cancelScheduled = mutation({
  args: { scheduledId: v.id("_scheduled_functions") },
  handler: async (ctx, { scheduledId }) => {
    await ctx.scheduler.cancel(scheduledId)
  },
})
```

## Step 8: Handle Failures

Actions don't automatically retry. Implement retry logic:

```typescript
export const processWithRetry = internalAction({
  args: { taskId: v.id("tasks"), attempt: v.optional(v.number()) },
  handler: async (ctx, { taskId, attempt = 1 }) => {
    try {
      // Attempt the operation
      await externalApiCall(taskId)

      // Record success
      await ctx.runMutation(internal.tasks.markComplete, { taskId })
    } catch (error) {
      if (attempt < 3) {
        // Retry with exponential backoff
        const delayMs = Math.pow(2, attempt) * 1000
        await ctx.scheduler.runAfter(delayMs, internal.tasks.processWithRetry, {
          taskId,
          attempt: attempt + 1,
        })
      } else {
        // Max retries reached, mark as failed
        await ctx.runMutation(internal.tasks.markFailed, {
          taskId,
          error: String(error),
        })
      }
    }
  },
})
```

</process>

<anti_patterns>
**Avoid:**

- Scheduling public functions (use `internal.*`)
- Not handling action failures (actions run at most once, no auto-retry)
- Scheduling too many functions at once (1000 limit per transaction)
- Forgetting to await `scheduler.runAfter` / `scheduler.runAt`
- Cron handlers that don't declare `args` when the cron definition passes args
  </anti_patterns>

<success_criteria>
Scheduled functions complete when:

- [ ] Mutations schedule internal functions
- [ ] Cron jobs defined in `convex/crons.ts`
- [ ] Handlers are internal functions
- [ ] Failure handling implemented for actions
- [ ] Jobs visible in dashboard Scheduler tab
- [ ] Can cancel scheduled jobs if needed
      </success_criteria>
