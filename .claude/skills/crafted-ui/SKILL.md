---
name: crafted-ui
description: Design rules for PayAt's Flutter UI so screens look hand-made by a product designer, not generated. Use before creating, restyling or reviewing any screen, widget, colour, font, spacing, icon, empty state or copy in this app.
---

# Crafted UI: PayAt design rules

PayAt is a **cash book**: people record payments and hand over reports.
The design language is a well-kept paper ledger. It uses warm paper, dark ink,
ruled lines, aligned figures and a single green accent, like the green ink
of an accounts stamp. Every decision should make the money easier to read.

Everything lives in `lib/core/theme.dart` (tokens) and `lib/widgets/common.dart`
(shared pieces). Use those. Never hard-code a colour, radius or font in a screen.

## 1. Avoid these signs of AI-generated UI

| Avoid | Do instead |
|---|---|
| Purple, indigo or cyan gradients, "glow" shadows | Flat surfaces. Separate them with 1px rules (`AppColors.line`) |
| An icon in a tinted rounded square on every card | Text labels. Icons only where they act (buttons, menus) |
| A different bright colour for each stat card | One accent (`AppColors.accent`). Everything else is ink and grey |
| "Good morning 👋", "Welcome back!", marketing taglines | Plain names: "Overview", "Sign in". Say what the screen shows |
| Feature-bullet lists with check icons on the login page | One honest sentence about the product |
| Random rainbow avatar colours | Neutral initials (ink on paper) |
| Everything `w800` bold | Hierarchy from size first, weight second (max `w600` in UI) |
| Big radius (16–24) everywhere | `Radii.sm` 6 for chips, `Radii.md` 8 for inputs/buttons, `Radii.lg` 10 for panels |
| Centred everything | Left-aligned text, right-aligned numbers |
| Cards inside cards | One panel level. Inside it, use rows and rules |
| Generic copy ("Something went wrong") | Say what happened and what to do next |

## 2. Colour

- Background `paper` (#F5F3EE). Panels are `surface` (white) with a `line` border.
- Text: `ink` for primary text, `ink2` for secondary text, `muted` for labels and hints.
- `accent` (deep green #1E5B44) is used for the primary action, the selected nav item,
  the grand total and focus rings. Use it **once or twice per screen**, not more.
- Payment modes have quiet, earthy colours (`AppColors.forMode`). Show them only as a
  6px dot or a thin bar segment, never as a filled chip background.
- `danger` is only for destructive actions and errors.

## 3. Type

- UI text: **Instrument Sans** (`AppType.sans`). Display figures and page titles:
  **Instrument Serif** (`AppType.serif`), which has a single weight (400), so never bold it.
- Every number uses tabular figures (`AppType.figures`) so columns line up.
- Scale: 11 (eyebrow, uppercase, +0.8 tracking) · 13 (secondary) · 14 (body) ·
  16 (row title) · 28 (page title, serif) · 44–52 (hero figure, serif).
- Money: currency symbol and amount together, right-aligned in lists and tables.

## 4. Space and layout

- 4-point grid: 4, 8, 12, 16, 20, 24, 32, 48. Page padding is 16 on phones and 32 on wide screens.
- Content max width is 1120 on wide screens, so it doesn't stretch edge to edge.
- Tables use 1px row rules, no zebra stripes and no coloured header fill. The header is an
  11px uppercase `muted` label. A total row sits under a **double rule**, like a ledger.
- Lists on phones are rows inside one panel with dividers, not a stack of separate cards.

## 5. Components

- Primary button: filled `accent`, 44px high, radius 8, `w600` label. One per view.
- Secondary: outlined with `lineStrong`. Tertiary: text button in `ink`.
- Inputs: label **above** the field (`FieldLabel`). No icons inside the field unless the
  icon does something (a password toggle, clearing a search).
- Data entry happens **inline in the Entries grid**, like a spreadsheet: a new or
  edited row turns into cells you type in (Enter saves, Esc cancels). Don't add
  popup or modal forms for entries. Dialogs are only for confirmations.
- Segmented choices (period, mode): `Segmented` from common.dart, not rows of chips.
- Empty states: one serif line and one sentence. No big circle icon.
- Loading: a thin `LinearProgressIndicator` at the top, not a centred spinner,
  except inside a button.

## 6. Motion

Use 150–200ms `easeOut` fades and size changes. No bounces, no scaling cards on hover.

## 7. Checklist before finishing a UI change

1. No gradient, glow, emoji or tinted-icon square was added.
2. Every colour, radius and font comes from `theme.dart`.
3. Numbers are tabular and right-aligned. Totals are clearly the strongest figure.
4. The accent appears only on the main action, the selection or the key total.
5. Copy is specific and short. No greetings or exclamation marks.
6. Check widths of 360px, 768px and 1280px: nothing overflows, and the wide layout uses the max width.
7. `flutter analyze` is clean.
