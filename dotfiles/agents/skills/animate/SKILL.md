---
name: animate
description: Build a web animation that feels right. Use when asked to animate something, add motion, make a component feel alive, or build a transition in CSS/Lit/WAAPI. Runs the decision sequence before writing code: whether it should animate at all, purpose, cheapest tool, properties, easing, duration, interruption, exit, reduced motion. For critiquing existing motion use review-animations; for jank use animation-performance.
---

# Building Animations

Trimmed extract from [emilkowalski/skill](https://github.com/emilkowalski/skill) (MIT, Copyright Emil Kowalski). React/Expo/Swift/Motion-library material removed; rules restated for plain CSS, Lit, and WAAPI.

## Operating posture

Make the call yourself. State the reasoning in one line. Do not present motion options as a menu. Write it so it passes review-animations the first time.

Two failures matter, worst first: animating something that should not animate, and animating the right thing with the wrong ingredients.

## Hard rules

- Run the sequence in order. The gate comes before any curve or duration.
- No invented values. Use the project's existing easing/duration tokens, or the tables below. Never invent a familiar-looking cubic-bezier.
- Extend existing tokens. Do not fork a parallel duration or easing system.
- Reduced-motion handling and hover gating ship with the animation, not after.
- Cheapest tool that works. Do not add a motion library for a fade.

## 1. Should it animate at all?

| Frequency                                        | Decision                            |
| ------------------------------------------------ | ----------------------------------- |
| 100+ times/day, or any keyboard-initiated action | No animation. Ever.                 |
| Tens of times/day (hover, list navigation)       | Near-imperceptible only, or nothing |
| Occasional (modal, drawer, toast)                | Standard animation                  |
| Rare / first-time (onboarding, success)          | Delight budget lives here           |

If the request fails this gate, say so and offer the non-motion alternative. Zero lines of code is a success here.

## 2. Purpose

Name one before continuing: feedback, spatial consistency, state indication, preventing a jarring change, explanation (onboarding/marketing only), or delight (rare tier only). Cannot name it: do not build it. Data the user is reading or acting on does not move for style.

## 3. Pick the tool

Walk down; stop at the first that fits:

| Need                                               | Tool                                                                         |
| -------------------------------------------------- | ---------------------------------------------------------------------------- |
| Hover, press, colour, class/attribute state toggle | CSS transition                                                               |
| Entry on mount, no JS state                        | CSS `@starting-style`                                                        |
| Predetermined motion while the page is busy        | CSS animation (transform/opacity run on the compositor)                      |
| Programmatic control without a library             | WAAPI (`element.animate()`)                                                  |
| Springs, gestures, exit physics                    | A motion library — only if the project already has one, or justify adding it |

CSS animations beat JS under load: a requestAnimationFrame loop drops frames while the browser loads, scripts, or paints.

## 4. Properties

- `transform` and `opacity` only. They skip layout and paint. (`clip-path` is the sanctioned fourth; measured `height` only for accordions.)
- Never `scale(0)`. Start from `scale(0.9-0.97)` + `opacity: 0`.
- `transform-origin` at the trigger for popovers, menus, tooltips. Modals are exempt; they stay centred.
- Percentages in `translate()` are relative to the element's own size. Prefer `translateY(100%)` over hardcoded pixels.
- Never drive a child's transform from a CSS variable changed on the parent. That recalculates styles for every child. Set `transform` on the element directly.

## 5. Easing and duration

Entering/exiting: `ease-out`. Moving on screen: `ease-in-out`. Hover/colour: `ease`. Constant motion: `linear`. Default: `ease-out`. Never `ease-in` on UI: it delays the exact moment the user is watching.

Built-in CSS easings are too weak for deliberate motion:

```css
--ease-out: cubic-bezier(0.23, 1, 0.32, 1);
--ease-in-out: cubic-bezier(0.77, 0, 0.175, 1);
--ease-drawer: cubic-bezier(0.32, 0.72, 0, 1);
```

| Element                | Duration  |
| ---------------------- | --------- |
| Button press           | 100-160ms |
| Tooltip, small popover | 125-200ms |
| Dropdown, select       | 150-250ms |
| Modal, drawer          | 200-500ms |

UI animations stay under 300ms. Modals, drawers, sheets, toasts are the exceptions. Reach for a spring only for drag with momentum, gestures, or something that must feel alive; keep bounce 0.1-0.3 and avoid it in most UI.

## 6. Interruption and exit

- Transitions, not keyframes, for anything triggered rapidly. Transitions retarget from the current value; keyframes restart from zero.
- Exit the way it entered. A toast that slides in from the bottom leaves through the bottom.
- Asymmetric timing where the user decides: slow deliberate phase (hold-to-confirm), snappy system response.

## 7. Reduced motion and pointer gating

Ship both with every animation:

```css
@media (prefers-reduced-motion: reduce) {
  .element {
    animation-name: fade;
  } /* opacity only; drop transform motion */
}

@media (hover: hover) and (pointer: fine) {
  .element:hover {
    transform: scale(1.05);
  } /* touch fires false hovers on tap */
}
```

Reduced motion means fewer and gentler, not zero: keep what aids comprehension, remove movement and position changes.

## Never ship

`transition: all`; `scale(0)` entrances; `ease-in` on UI; weak built-in easing on deliberate motion; animation on keyboard or 100+/day actions; UI duration over 300ms without a stated reason; `transform-origin: center` on trigger-anchored popovers; keyframes on rapidly triggered elements; layout properties (`width`, `height`, `margin`, `padding`, `top`, `left`) instead of `transform`/`opacity`; ungated `:hover` motion; missing reduced-motion handling; everything entering at once where a 30-80ms stagger belongs.

## Output

Write the code, then in a few lines: the gate result (frequency tier + named purpose, including anything rejected and why), the ingredients (tool, properties, curve, duration), and what to feel-check in DevTools or at reduced speed when feel cannot be judged from code.
