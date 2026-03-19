# Workflow: Deploy to Production

<required_reading>
**Read these reference files NOW:**

1. references/best-practices.md
   </required_reading>

<process>
## Step 1: Pre-deployment Checklist

Before deploying, verify:

- [ ] All tests pass: `npm test`
- [ ] TypeScript compiles: `npx tsc --noEmit`
- [ ] No ESLint errors: `npm run lint`
- [ ] Schema changes are backward compatible
- [ ] Argument validators on all public functions
- [ ] Authentication checks in place
- [ ] No hardcoded secrets in code

## Step 2: Create Production Deployment

If you haven't already:

```bash
# Deploy to production (deploy targets prod by default)
npx convex deploy
```

The first time you run `npx convex deploy`, it will automatically provision the production deployment for your project. No `--prod` flag is needed -- `deploy` targets production by default.

## Step 3: Set Environment Variables

In Convex Dashboard:

1. Go to your production deployment
2. Settings → Environment Variables
3. Add all required variables:
   - `CLERK_JWT_ISSUER_DOMAIN`
   - `STRIPE_SECRET_KEY`
   - etc.

```bash
# Or via CLI (env commands need --prod to target the production deployment)
npx convex env set CLERK_JWT_ISSUER_DOMAIN "https://..." --prod
npx convex env list --prod
```

## Step 4: Deploy Code

```bash
# Deploy to production (deploy targets prod by default)
npx convex deploy
```

This will:

- Push schema changes
- Deploy all functions
- Update indexes

## Step 5: Handle Schema Migrations

### Adding new tables/fields (safe):

```typescript
// Just add to schema and deploy
users: defineTable({
  ...existingFields,
  newField: v.optional(v.string()),  // Optional for existing docs
}),
```

### Adding required fields (requires migration):

```typescript
// 1. Add as optional first
newField: v.optional(v.string()),

// 2. Deploy
npx convex deploy

// 3. Run migration to backfill
export const backfillNewField = internalMutation({
  handler: async (ctx) => {
    const docs = await ctx.db.query("users")
      .filter(q => q.eq(q.field("newField"), undefined))
      .take(100);

    for (const doc of docs) {
      await ctx.db.patch(doc._id, { newField: "default" });
    }

    return docs.length;
  },
});

// 4. Run migration until complete
// 5. Make field required
newField: v.string(),

// 6. Deploy again
```

### Adding indexes (may be slow):

```typescript
// For large tables, use staged indexes
.index("by_email", { fields: ["email"], staged: true })

// Deploy, wait for backfill in dashboard
// Then remove staged: true and deploy again
```

## Step 6: Configure Frontend

Update frontend environment:

```bash
# .env.production
VITE_CONVEX_URL=https://your-production.convex.cloud
```

Or for Next.js:

```bash
NEXT_PUBLIC_CONVEX_URL=https://your-production.convex.cloud
```

## Step 7: Verify Deployment

1. Check dashboard for deployment status
2. Test critical paths in production:
   - Authentication flow
   - Core CRUD operations
   - Scheduled functions
   - HTTP endpoints

```bash
# Test HTTP endpoint
curl https://your-production.convex.site/api/health
```

## Step 8: Monitor Production

### Dashboard monitoring:

- **Logs** - Check for errors
- **Functions** - Monitor execution times
- **Scheduler** - Verify cron jobs running

### Set up alerts:

1. Dashboard → Settings → Alerts
2. Configure email notifications for:
   - Function errors
   - High latency
   - Failed scheduled functions

## Step 9: Rollback if Needed

Convex does not have a dedicated CLI rollback command. To roll back, redeploy a previous known-good version of your code:

```bash
# Revert to the last known-good commit
git checkout <previous-commit-sha>

# Redeploy that version to production
npx convex deploy

# Or in CI, revert the commit and push to trigger a new deploy
git revert HEAD
git push origin main
```

You can also use the Convex Dashboard to view deployment history and monitor the state of your production deployment.

## Step 10: CI/CD Pipeline

### GitHub Actions example:

```yaml
# .github/workflows/deploy.yml
name: Deploy
on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 20

      - run: npm ci
      - run: npm test
      - run: npx tsc --noEmit

      - name: Deploy to Convex
        run: npx convex deploy
        env:
          CONVEX_DEPLOY_KEY: ${{ secrets.CONVEX_DEPLOY_KEY }}
```

### Get deploy key:

1. Dashboard → Settings → Deploy Keys
2. Create new key
3. Add to GitHub Secrets as `CONVEX_DEPLOY_KEY`

## Step 11: Preview Deployments (Optional)

Preview deployments require a **Preview Deploy Key** (not a regular deploy key). Generate one from Dashboard > Settings > Deploy Keys. The `--preview-create` flag can only be used with a preview deploy key.

For PR previews:

```yaml
# .github/workflows/preview.yml
name: Preview
on: pull_request

jobs:
  preview:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
      - run: npm ci

      - name: Create Preview
        run: |
          npx convex deploy --preview-create "pr-${{ github.event.pull_request.number }}"
        env:
          CONVEX_DEPLOY_KEY: ${{ secrets.CONVEX_DEPLOY_KEY }}
```

</process>

<production_checklist>
Pre-deploy:

- [ ] Tests pass
- [ ] TypeScript compiles
- [ ] No lint errors
- [ ] Schema migrations planned

Deploy:

- [ ] Environment variables set
- [ ] Code deployed
- [ ] Schema synced
- [ ] Indexes built

Post-deploy:

- [ ] Critical paths tested
- [ ] Logs checked for errors
- [ ] Monitoring configured
- [ ] Rollback plan ready
      </production_checklist>

<success_criteria>
Production deployment complete when:

- [ ] Code deployed to production
- [ ] Environment variables configured
- [ ] Schema migrated safely
- [ ] All critical paths working
- [ ] Monitoring in place
- [ ] CI/CD pipeline configured
      </success_criteria>
