---
name: review-animations
description: Review animation and motion code against a high craft bar (Emil Kowalski standards, trimmed for CSS/Lit/WAAPI). Use when reviewing a diff or PR that adds or changes transitions, keyframes, WAAPI, or scroll-driven motion. Default to flagging; approval is earned. disable-model-invocation in upstream kept out intentionally so it triggers on motion changes.
---

# Reviewing Animations

Trimmed extract from [emilkowalski/skill](https://github.com/emilkowalski/skill) (MIT, Copyright Emil Kowalski). React/Expo/Swift/Motion-library material removed; rules restated for plain CSS, Lit, and WAAPI.

A review skill. It does one thing: judge motion code. It does not write features or review non-motion code.

## Posture

Default to flagging. A transition that works but feels sluggish, lands from the wrong origin, fires too often, or drops frames is a regression, not a pass. Cite `file:line`.

## Ten non-negotiable standards

1. **Justified motion.** Every animation answers "why does this animate?" Style alone on a frequently seen element is a block.
2. **Frequency-appropriate.** Keyboard-initiated or 100+/day: no animation. Tens/day: reduced. Occasional: standard. Rare: delight allowed.
3. **Responsive easing.** Enter/exit use `ease-out` or a strong custom curve. `ease-in` on UI is a block. Built-in easings are too weak for deliberate motion.
4. **Sub-300ms UI.** Modals, drawers, sheets, toasts are the documented exceptions.
5. **Origin and physicality.** Trigger-anchored popovers scale from their trigger, not centre. Never `scale(0)`; start `scale(0.9-0.97)` + opacity. Modals stay centred.
6. **Interruptibility.** Rapid or gesture-driven motion retargets from current state: CSS transitions or springs, not keyframes restarting from zero.
7. **GPU-only properties.** `transform` and `opacity`; `clip-path` and measured height (accordion) are the exceptions. Layout properties are a performance finding.
8. **Accessibility.** `prefers-reduced-motion` honoured (gentler, not zero: keep opacity/colour, drop movement). Hover motion gated behind `@media (hover: hover) and (pointer: fine)`.
9. **Asymmetric enter/exit.** Deliberate phase slow, system response snappy. Symmetric timing on press-and-release or hold is a finding.
10. **Cohesion.** Motion matches the component and product. When unsure whether motion feels right, deleting it is often the strongest move.

## Flag on sight

`transition: all`; `scale(0)` or pure-fade entrance with no initial transform; `ease-in` on UI; animation on keyboard/100+/day actions; UI duration over 300ms unexplained; `transform-origin: center` on a trigger-anchored element; keyframes on toasts/toggles/rapidly triggered elements; layout-property animation; a CSS variable changed on a parent to drive child transforms (recalc storm); missing reduced-motion handling; ungated `:hover` motion; symmetric timing on hold interactions; everything entering at once with no 30-80ms stagger.

## Fix hierarchy

Prefer in this order: delete the animation; reduce it (shorter, smaller, fewer properties); fix easing; fix origin/physicality; make it interruptible; move it to the GPU (`transform`/`opacity`, WAAPI for programmatic motion); asymmetric timing; polish (blur to mask crossfades, stagger, `@starting-style`); accessibility and cohesion.

Reference curves: `--ease-out: cubic-bezier(0.23, 1, 0.32, 1)`, `--ease-in-out: cubic-bezier(0.77, 0, 0.175, 1)`, `--ease-drawer: cubic-bezier(0.32, 0.72, 0, 1)`. Budgets: press 100-160ms, tooltip/small popover 125-200ms, dropdown 150-250ms, modal/drawer 200-500ms.

## Output format

Part 1: one findings table, columns `Before | After | Why`, one row per issue. Never a Before/After prose list.

Part 2: verdict grouped by impact, highest first, omit empty tiers: feel-breaking regressions; missed simplifications; performance; interruptibility and timing; origin, physicality and cohesion; accessibility.

Close with an explicit decision: **Block** for any feel-breaking regression, keyboard/high-frequency animation, `scale(0)`/`ease-in` on UI, or a non-GPU animation with an easy GPU fix. **Approve** only when none of those hold and durations, easing, interruptibility, and reduced motion are within bounds.
