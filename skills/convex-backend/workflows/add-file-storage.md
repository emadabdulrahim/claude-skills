# Workflow: Add File Storage

<required_reading>
**Read these reference files NOW:**

1. references/functions.md
2. references/best-practices.md
   </required_reading>

<process>
## Step 1: Generate Upload URL

Create a mutation that generates an upload URL:

```typescript
// convex/files.ts
import { mutation, query } from "./functions"
import { v } from "convex/values"

export const generateUploadUrl = mutation({
  args: {},
  handler: async (ctx) => {
    return await ctx.storage.generateUploadUrl()
  },
})
```

## Step 2: Upload from Client

```typescript
// React component
import { useMutation } from "convex/react";
import { api } from "../convex/_generated/api";

function FileUploader() {
  const generateUploadUrl = useMutation(api.files.generateUploadUrl);
  const saveFile = useMutation(api.files.saveFile);

  const handleUpload = async (event: React.ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    if (!file) return;

    // Step 1: Get upload URL from Convex
    const uploadUrl = await generateUploadUrl();

    // Step 2: Upload file to Convex storage
    const result = await fetch(uploadUrl, {
      method: "POST",
      headers: { "Content-Type": file.type },
      body: file,
    });

    const { storageId } = await result.json();

    // Step 3: Save reference in database
    await saveFile({
      storageId,
      fileName: file.name,
      contentType: file.type,
    });
  };

  return <input type="file" onChange={handleUpload} />;
}
```

## Step 3: Save File Reference

```typescript
// convex/files.ts
export const saveFile = mutation({
  args: {
    storageId: v.id("_storage"),
    fileName: v.string(),
    contentType: v.string(),
  },
  handler: async (ctx, { storageId, fileName, contentType }) => {
    return ctx.db.insert("files", {
      storageId,
      fileName,
      contentType,
      uploadedBy: ctx.user._id,
      uploadedAt: Date.now(),
    })
  },
})
```

## Step 4: Update Schema

```typescript
// convex/schema.ts
files: defineTable({
  storageId: v.id("_storage"),
  fileName: v.string(),
  contentType: v.string(),
  uploadedBy: v.id("users"),
  uploadedAt: v.number(),
})
  .index("by_uploader", ["uploadedBy"]),
```

## Step 5: Serve Files

### Get file URL:

```typescript
export const getFileUrl = query({
  args: { fileId: v.id("files") },
  handler: async (ctx, { fileId }) => {
    const file = await ctx.db.get("files", fileId)
    if (!file) return null

    const url = await ctx.storage.getUrl(file.storageId)
    return { ...file, url }
  },
})
```

### Serve via HTTP (for custom headers):

```typescript
// convex/http.ts
http.route({
  pathPrefix: "/files/",
  method: "GET",
  handler: httpAction(async (ctx, request) => {
    const url = new URL(request.url)
    const fileId = url.pathname.split("/").pop()

    const file = await ctx.runQuery(internal.files.get, { id: fileId })
    if (!file) {
      return new Response("Not found", { status: 404 })
    }

    const blob = await ctx.storage.get(file.storageId)
    if (!blob) {
      return new Response("File not found", { status: 404 })
    }

    return new Response(blob, {
      headers: {
        "Content-Type": file.contentType,
        "Content-Disposition": `inline; filename="${file.fileName}"`,
      },
    })
  }),
})
```

## Step 6: Delete Files

```typescript
export const deleteFile = mutation({
  args: { fileId: v.id("files") },
  handler: async (ctx, { fileId }) => {
    const file = await ctx.db.get("files", fileId)
    if (!file) throw new ConvexError("File not found")

    // Check ownership
    if (file.uploadedBy !== ctx.user._id) {
      throw new ConvexError("Not authorized")
    }

    // Delete from storage
    await ctx.storage.delete(file.storageId)

    // Delete database record
    await ctx.db.delete("files", fileId)
  },
})
```

## Step 7: Store Files from Actions

For files from external APIs:

```typescript
export const downloadAndStore = internalAction({
  args: { url: v.string() },
  handler: async (ctx, { url }) => {
    // Fetch file from external URL
    const response = await fetch(url)
    const blob = await response.blob()

    // Store in Convex
    const storageId = await ctx.storage.store(blob)

    // Save reference
    await ctx.runMutation(internal.files.save, {
      storageId,
      fileName: url.split("/").pop() ?? "download",
      contentType:
        response.headers.get("Content-Type") ?? "application/octet-stream",
    })

    return storageId
  },
})
```

## Step 8: Get File Metadata

> **`ctx.storage.getMetadata()` is deprecated.** Use `ctx.db.system.get("_storage", storageId)` instead.

```typescript
export const getMetadata = query({
  args: { storageId: v.id("_storage") },
  handler: async (ctx, { storageId }) => {
    // Query the _storage system table directly
    const metadata = await ctx.db.system.get("_storage", storageId)
    return metadata
    // Returns: { _id, _creationTime, contentType, sha256, size }
  },
})

export const listAllFiles = query({
  args: {},
  handler: async (ctx) => {
    // List all files from the _storage system table
    // You can also use .paginate() for large collections
    return await ctx.db.system.query("_storage").collect()
  },
})
```

## Step 9: Display Files

```typescript
// React component
function FileDisplay({ fileId }: { fileId: Id<"files"> }) {
  const file = useQuery(api.files.getFileUrl, { fileId });

  if (!file?.url) return <Loading />;

  if (file.contentType.startsWith("image/")) {
    return <img src={file.url} alt={file.fileName} />;
  }

  return (
    <a href={file.url} download={file.fileName}>
      Download {file.fileName}
    </a>
  );
}
```

</process>

<success_criteria>
File storage complete when:

- [ ] Upload URL generation works
- [ ] Files upload from client
- [ ] File references saved in database
- [ ] Files can be retrieved via URL
- [ ] File deletion works (storage + db)
- [ ] Access control enforced
      </success_criteria>
