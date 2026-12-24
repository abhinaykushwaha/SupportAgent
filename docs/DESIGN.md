# Design System: Precision Tactile & Architectural

> **Core rule:** Zero AI slop. No purple/indigo glowing gradients, no neon shadows, no floating cartoon blobs, and no emoji spam in UI labels. Every surface uses Tailwind CSS classes or external stylesheet tokens — **never** inline `style="..."` attributes (to comply with strict `Content-Security-Policy`).

---

## 1. Dual-Surface Color Tokens

### Surface A: "Obsidian & Hairline" (Agent Inbox, Articles Editor, Admin Console, Reports)
- **Canvas:** `#0B0D10` (`--bg-canvas`)
- **Panel / Sidebar:** `#11141A` (`--bg-panel`)
- **Elevated Card / Modal / `Cmd+K`:** `#171B23` (`--bg-elevated`)
- **Hairline Border:** `rgba(255, 255, 255, 0.08)` (`--border-hairline`)
- **Top-Edge Highlight:** `rgba(255, 255, 255, 0.12)` (`--border-top-highlight`)
- **Text Primary:** `#F3F4F6` (`--text-primary`)
- **Text Secondary / Muted:** `#9CA3AF` / `#6B7280` (`--text-muted`)
- **Primary Accent:** `#3B82F6` (crisp cobalt) with `#2563EB` hover
- **Semantic Status Badges:**
  - `critical`: `#EF4444` text on `rgba(239, 68, 68, 0.12)` border `rgba(239, 68, 68, 0.3)`
  - `high`: `#F59E0B` text on `rgba(245, 158, 11, 0.12)` border `rgba(245, 158, 11, 0.3)`
  - `normal` / `open`: `#3B82F6` text on `rgba(59, 130, 246, 0.12)` border `rgba(59, 130, 246, 0.3)`
  - `bot` / `pending`: `#9CA3AF` text on `rgba(156, 163, 175, 0.12)` border `rgba(156, 163, 175, 0.25)`
  - `resolved`: `#10B981` text on `rgba(16, 185, 129, 0.12)` border `rgba(16, 185, 129, 0.3)`

### Surface B: "Warm Paper & Ink" (Public Help Center, Login / 2FA, Invites, Public Help Form)
- **Canvas:** `#FAF9F6` (`--paper-canvas`)
- **Card / Surface:** `#FFFFFF` (`--paper-surface`)
- **Subtle Drafting Tint:** `#F3F1EC` (`--paper-muted`)
- **Hairline Border:** `#E5E2DC` (`--paper-border`)
- **Ink Primary:** `#111318` (`--ink-primary`)
- **Ink Secondary:** `#525866` (`--ink-secondary`)
- **Accent:** `#111318` (primary ink CTA) / `#2563EB` (links & focus rings)

### Surface C: Adaptive Embeddable Widget (Iframe & Mobile WebView)
- Uses per-`app_id` `--widget-accent` CSS custom property (default `#0F172A`) on a crisp `#FFFFFF` / `#F8FAFC` shell with `1px` `#E2E8F0` hairlines and `viewport-fit=cover`.

---

## 2. Typography
- **UI & Editorial Sans:** `Inter`, `Plus Jakarta Sans`, `system-ui`, `-apple-system`, `sans-serif`
- **Technical / Monospace:** `JetBrains Mono`, `ui-monospace`, `SFMono-Regular`, `monospace` (for conversation IDs, shortcuts, timestamps, audit logs, ES256 keys, and `Cmd+K` hints)
- **Scale:**
  - `11px`–`12px` (`0.75rem`) uppercase/tracked metadata & table headers
  - `13px`–`14px` (`0.875rem`) high-density inbox rows & form inputs
  - `15px`–`16px` (`1rem`) editorial Help Center body (`line-height: 1.65`)
  - `24px`–`36px` tight-tracked headings (`letter-spacing: -0.025em`)

---

## 3. Spacing, Elevation & Graphics
- **Spacing:** `4px` base grid (`4, 8, 12, 16, 24, 32, 48px`).
- **Elevation:** Flat hairlines for resting cards; layered Z-axis shadow + `1px` top-edge highlight on modals, `Cmd+K` palette, and the floating widget launcher.
- **Patterns & Icons:** Inline monochrome `1.5px` stroke SVGs (Lucide/Phosphor style), subtle SVG dot-grid / drafting-line backgrounds, and clean SVG sparklines for reports.
- **3D Depth:** Pure CSS `perspective(900px)` + lightweight Stimulus mouse-tilt on Help Center hero & Auth split-screen, automatically disabled under `@media (prefers-reduced-motion: reduce)`.

---

## 4. Motion & Performance
- **Spring Easing:** `cubic-bezier(0.16, 1, 0.3, 1)` (`180ms–260ms`) for drawers, widget open/close, and Turbo Stream messages.
- **Tactile Press:** `active:scale-[0.98]` on interactive buttons.
- **GPU-Only:** Animate strictly `transform` and `opacity` so 10,000+ conversation lists stay at 60fps.
