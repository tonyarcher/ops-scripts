---
name: animation-performance
description: Diagnose janky web animation and keep motion inside the frame budget. Use when animation drops frames, stutters, or feels heavy; when choosing which CSS property to animate; or when reaching for will-change or GPU layers. For easing/duration/whether-to-animate use animate; for whole-motion review use review-animations.
---

# Animation Performance

Trimmed extract from [emilkowalski/skill](https://github.com/emilkowalski/skill) (MIT, Copyright Emil Kowalski). React/Expo/Swift/Motion-library material removed; rules restated for plain CSS, Lit, and WAAPI.

A diagnostic skill. The question is never "does it look right?" but "does each frame finish in time?"

## Cost tiers

| Tier                       | Properties                                                            | Cost                                                     |
| -------------------------- | --------------------------------------------------------------------- | -------------------------------------------------------- |
| Composite only             | `transform`, `opacity`                                                | Cheapest. Own layer, no re-measure.                      |
| Paint + composite          | `box-shadow`, `border-radius`, `color`                                | No re-measuring, redraw every frame.                     |
| Layout + paint + composite | `width`, `height`, `padding`, `margin`, `top`, `left`, `border-width` | Most expensive. One growing element can move everything. |

Swap down a tier: grow/shrink with `scale()` instead of `width`/`height`; move with `translate()` (percentages are relative to the element's own size) instead of `top`/`left`/`margin`; swap presence with `opacity` then `visibility: hidden` at the end so clicks stop landing. An animated `box-shadow` repaints every frame; `filter: drop-shadow()` composites in Chrome but may repaint in other engines, so measure.

Layout properties also move the wrong things: animating a sidebar's `margin-left` re-lays-out the neighbouring content 60 times a second; `translateX` does not.

## Where it runs

JavaScript with `requestAnimationFrame` runs on the main thread and competes with loading, scripting, and painting; a busy main thread means a late frame. CSS transitions/keyframes and WAAPI (`element.animate()`) can be hardware-accelerated off the main thread. Reliably accelerated: `transform` and `opacity`. Gaining support: `filter`, `clip-path`, `background-color`.

Watch for motion that runs while the page does heavy work: page transitions, tab indicators during navigation, anything firing alongside data fetching. Move predetermined motion to CSS; it keeps animating while the main thread is busy.

Acceleration is progressive enhancement: browsers silently decline it under varying conditions. Percentages are still the right call for elements of unknown size; correctness beats a best-effort optimisation.

## Traps that look correct

- **Framework state per frame.** Setting state (React `setState`, a Lit property driving re-render, a store write) inside `requestAnimationFrame`, `pointermove`, `scroll`, or drag handlers re-renders every frame and blows the budget. Write `element.style.transform` or use WAAPI instead. Look for state updates in those handlers.
- **CSS variable on a parent.** Changing `--drag` on a container that a child's `translateY()` reads recalculates styles for every descendant, every frame, and slows as content grows. Set `transform` on the element itself.
- **Blur.** `filter: blur()` gets expensive fast, especially in Safari. Keep animated blur under 20px; 2-5px is enough to soften a crossfade.
- **Diagnostics signature.** If the animation degrades as content grows with no re-renders involved, suspect inherited-variable recalculation first.

## will-change

A browser can hand an animation from CPU to GPU mid-flight, and the hand-off can shift the element by a pixel at the start or end. Treat `will-change` as a targeted, measured fix for a diagnosed layer problem, added with the animation and removed when the diagnosis no longer holds. Do not spray it preemptively.

## Workflow

1. Find what animates: search for `transition`, `@keyframes`, `element.animate(`, `requestAnimationFrame`, and scroll/pointer handlers.
2. Classify each animated property by tier; check what else the page is doing while it runs; check for state-per-frame and parent-variable transforms.
3. Report: the property/tier problem, the driver problem (main thread vs compositor), and the cheapest fix in that order — usually: move the property to `transform`/`opacity`, move the driver to CSS/WAAPI, then measure again in DevTools performance tooling before claiming a win.
