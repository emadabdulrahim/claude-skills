---
name: css-craft
description: Expert CSS knowledge for building fluid, resilient interfaces. Covers intrinsic layout (breakpoint-free grids, flex wrapping, clamp/min/max), modern CSS features (interpolate-size, @starting-style, anchor positioning, :has(), field-sizing, oklch, color-mix, light-dark), Safari/iOS quirks and workarounds, shadow/ring clipping fixes, pseudo-element patterns, mobile performance, and real-device testing. This skill should be used when writing responsive CSS, debugging Safari issues, optimizing mobile layouts, building marketing/landing pages, eliminating media queries, fixing clipped shadows or focus rings, working with colors and dark mode, or polishing UI across viewports. Triggers on: responsive, mobile, safari, iOS, fluid layout, intrinsic design, breakpoint, media query, clamp, minmax, auto-fill, auto-fit, container query, viewport units, dvh, svh, safe area, overflow clip, sticky, tap target, touch, aspect-ratio, subgrid, text-wrap balance, field-sizing, interpolate-size, starting-style, anchor positioning, scrollbar-gutter, mobile polish, landing page, marketing page, shadow clipped, ring clipped, outline clipped, overflow shadow, oklch, color-mix, light-dark, dark mode color, pseudo-element, before, after, fade gradient, tap target expansion.
---

# CSS Craft

Expert-level CSS for building interfaces that adapt intrinsically, render correctly on Safari, and perform well on mobile.

## The Governing Principle

**Describe constraints, not breakpoints.** Use `minmax()`, `clamp()`, `min()`, `max()`, intrinsic sizing keywords, and flex wrapping to tell the browser the range of acceptable values. Let it resolve the layout at every viewport width continuously. Only reach for a media query when the change is **qualitative** (show/hide an element, reorder content, swap navigation patterns), never quantitative (column count, spacing amount, font size).

## Do I Need a Media Query?

```
Is this about column count or spacing?
├── Yes → Use auto-fill/minmax grid or flex-wrap. No query needed.
└── No
    Is this about font size or padding scaling?
    ├── Yes → Use clamp(). No query needed.
    └── No
        Does the component need to adapt to its own container width?
        ├── Yes → Use a container query.
        └── No
            Is this a page-level structural change (nav pattern, sidebar visibility)?
            └── Yes → Use a media query. This is what they're for.
```

## Safari CSS Reset

Apply to every project. Prevents the most common Safari issues:

```css
body {
  -webkit-font-smoothing: antialiased;
}

input, select, textarea {
  font-size: max(16px, 1rem); /* prevent iOS zoom on focus */
}

.needs-clip {
  overflow: clip; /* not hidden — doesn't break sticky, no scroll context */
}

.has-rounded-children {
  overflow: clip;      /* clip content to rounded corners */
  isolation: isolate;  /* fix Safari bug where transforms escape the clip */
}
```

And in the viewport meta tag:

```html
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
```

## Shadow / Ring Clipping Quick Fix

When `box-shadow`, `outline`, or `ring` gets clipped by a scrollable parent (`overflow-y: auto`):

```css
.scroll-parent {
  overflow-y: auto;
  padding-inline: 8px;   /* breathing room for shadow */
  margin-inline: -8px;   /* cancel layout shift */
}
```

Tailwind: `overflow-y-auto px-2 -mx-2`. See `modern-css-techniques.md` section 13 for the full decision tree.

## Reference Files

Load the appropriate reference based on the task:

| Task | Reference |
|---|---|
| Layout, grids, spacing, fluid design, eliminating breakpoints | [intrinsic-layout.md](references/intrinsic-layout.md) |
| Modern CSS features, reducing JS, new APIs, color, pseudo-elements | [modern-css-techniques.md](references/modern-css-techniques.md) |
| Safari/iOS bugs, workarounds, quirks | [safari-quirks.md](references/safari-quirks.md) |
| Testing on real devices, pre-ship checklist | [testing-checklist.md](references/testing-checklist.md) |

When reviewing or writing CSS, read the relevant reference file(s) first to apply expert-level patterns. For Safari debugging, always start with `safari-quirks.md`.
