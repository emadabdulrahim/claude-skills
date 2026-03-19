# Workflow: Debug Convex Functions

<required_reading>
**Read these reference files NOW:**

1. references/error-handling.md
2. references/functions.md
3. references/anti-patterns.md
   </required_reading>

<process>
## Step 1: Check Dashboard Logs

1. Go to https://dashboard.convex.dev
2. Select your project
3. Click **Logs** tab
4. Filter by function name or time

Look for:

- Error messages
- Stack traces
- Console.log output
- Function execution times

## Step 2: Add Logging

```typescript
export const myFunction = mutation({
  args: { id: v.id("items") },
  handler: async (ctx, { id }) => {
    console.log("Starting myFunction with id:", id)

    const item = await ctx.db.get(id)
    console.log("Found item:", item)

    if (!item) {
      console.error("Item not found:", id)
      throw new ConvexError("Item not found")
    }

    console.log("Processing complete")
    return item
  },
})
```

## Step 3: Common Issues and Fixes

### Issue: Function not found

```
Error: Could not find public function for 'api.users.get'
```

**Causes:**

- Function not exported
- Typo in function name
- File not in convex/ directory
- Missing `npx convex dev` sync

**Fix:**

```typescript
// Ensure function is exported
export const get = query({ ... });  // Must have 'export'
```

### Issue: Argument validation failed

```
Error: Validator error: Expected string, got undefined
```

**Causes:**

- Missing required argument
- Wrong argument type
- Typo in argument name

**Fix:**

```typescript
// Check client is passing correct args
const result = await get({ id: userId });  // Not { userId }

// Check validator matches expected args
args: { id: v.id("users") },  // Matches what client sends
```

### Issue: Document not found

```
Error: Document not found
```

**Causes:**

- Wrong ID
- Document was deleted
- Looking in wrong table

**Fix:**

```typescript
const doc = await ctx.db.get(id)
if (!doc) {
  console.log("Document not found, ID was:", id)
  // Check if ID is for correct table
  // Check if document exists in dashboard
}
```

### Issue: Index not found

```
Error: Index 'by_email' not found on table 'users'
```

**Causes:**

- Index not defined in schema
- Schema not deployed
- Typo in index name

**Fix:**

```typescript
// schema.ts - add index
users: defineTable({ ... })
  .index("by_email", ["email"]),

// Then redeploy
// npx convex dev
```

### Issue: Unauthorized

```
Error: Not authenticated
```

**Causes:**

- User not logged in
- Auth provider misconfigured
- Token expired

**Fix:**

```typescript
// Check identity exists
const identity = await ctx.auth.getUserIdentity()
console.log("Identity:", identity)

// Ensure auth.config.ts is correct
// Check environment variables in dashboard
```

### Issue: Transaction too large

```
Error: Transaction too large
```

**Causes:**

- Too many documents read/written
- Documents too large

**Fix:**

```typescript
// Use pagination instead of collect()
const page = await ctx.db.query("items").paginate(paginationOpts)

// Break into smaller batches
for (const batch of chunks(items, 100)) {
  await processBatch(batch)
}
```

### Issue: Floating promises

```
// No error shown, but data not saved
```

**Causes:**

- Forgot to await promise

**Fix:**

```typescript
// BAD
ctx.db.insert("items", data)

// GOOD
await ctx.db.insert("items", data)
```

## Step 4: Test in Dashboard

1. Go to **Functions** tab
2. Find your function
3. Click **Run** button
4. Enter test arguments as JSON
5. Check result and logs

## Step 5: Use TypeScript Errors

```bash
# Check for type errors
npx tsc --noEmit

# Common issues:
# - Wrong argument types
# - Missing awaits
# - Incorrect return types
```

## Step 6: Check Query Performance

In dashboard Logs, look for:

- Slow queries (>100ms)
- Full table scans
- Missing index usage

```typescript
// Add index for slow queries
.withIndex("by_field", q => q.eq("field", value))

// Limit results
.take(100)  // Instead of .collect()
```

## Step 7: Debug Scheduled Functions

Check **Scheduler** tab in dashboard:

- See pending/completed jobs
- Check failure reasons
- View execution logs

```typescript
// Add logging to scheduled functions
export const scheduledTask = internalMutation({
  handler: async (ctx) => {
    console.log("Scheduled task starting at", Date.now())
    try {
      // ... task logic
      console.log("Scheduled task completed")
    } catch (error) {
      console.error("Scheduled task failed:", error)
      throw error
    }
  },
})
```

## Step 8: Debug HTTP Actions

```bash
# Test with curl
curl -X POST https://your-deployment.convex.site/api/endpoint \
  -H "Content-Type: application/json" \
  -d '{"key": "value"}'

# Check response
curl -v https://your-deployment.convex.site/api/endpoint
```

Check dashboard Logs filtered to HTTP actions.

</process>

<debugging_checklist>

- [ ] Check dashboard Logs for errors
- [ ] Add console.log statements
- [ ] Verify function is exported
- [ ] Check argument validators match client calls
- [ ] Verify indexes exist for queries
- [ ] Ensure all promises are awaited
- [ ] Check auth configuration
- [ ] Test function directly in dashboard
- [ ] Run `npx tsc --noEmit` for type errors
      </debugging_checklist>
