---
title: Auditing Shopify and WooCommerce Purchase Flows for EAA / BFSG Anlage 3
description: A technical walkthrough of auditing ecommerce purchase flows for the EAA and Germany's BFSG, including Anlage 3 accessibility statements.
tags: accessibility, ecommerce, webdev, shopify
published: true
---

# Auditing Shopify and WooCommerce Purchase Flows for EAA / BFSG Anlage 3

Most accessibility audits start on the homepage. For ecommerce under the European Accessibility Act (EAA) and Germany's BFSG, that is the wrong place to stop. The purchase flow — product page, cart, checkout, payment, confirmation — is where a barrier costs a customer a transaction, and where regulators can most clearly tie a technical failure to a denied service.

## Why the purchase flow, not just the homepage

A storefront can pass a homepage scan and still block a keyboard or screen-reader user at the one step that matters. Audit the full journey a buyer must complete, in order, on both Shopify and WooCommerce, because each platform fails in different places: Shopify themes and checkout extensions, WooCommerce plugins and block-based checkout.

## What to check at each step

- **Product page:** name, price, variants and the add-to-cart control are programmatically labelled; variant selection is keyboard-operable and announces changes.
- **Cart:** quantity controls and remove actions have accessible names; totals update is announced, not only shown visually.
- **Checkout forms:** every input has a persistent label (not placeholder-only), errors are identified in text and linked to the field, and required fields are not conveyed by colour alone.
- **Payment:** embedded payment frames keep a logical focus order, and time limits warn before expiring.
- **Confirmation:** order status is available as text, and the confirmation does not rely on an image or icon alone.

## Cross-cutting technical checks

- Keyboard focus is visible and never trapped in drawers, modals or cookie banners.
- Contrast passes for text, prices, buttons and form borders in their actual states (hover, focus, disabled, error).
- Headings and landmarks describe the page structure; skip links reach the main content and the checkout form.
- Images that convey product information have text alternatives; decorative images are hidden from assistive technology.
- Language of the page, and of any language switcher, is correctly declared for screen readers.

## Anlage 3: the accessibility statement

Germany's BFSG Anlage 3 sets out what the accessibility statement (Erklärung zur Barrierefreiheit) must contain: which parts of the service are not yet accessible and why, how users can report barriers, and how to contact the enforcement body. An audit is only half the job — the findings must be reflected honestly in that statement, and the statement must be updated as barriers are fixed. A statement that claims full conformance while checkout fails keyboard testing is itself a compliance risk.

## Turning findings into a fix list

Rank findings by whether they block a purchase, then by how many buyers they affect. Fix blockers in templates and checkout configuration first, re-test the same journey end to end, and record the date and scope of each re-test so the Anlage 3 statement can cite it.

## Run a first check on your own store

Camber runs a free technical baseline check of a storefront — including the signals above — and drafts the Anlage 3 statement from the findings: [camber.omnilert.tech/scan](https://camber.omnilert.tech/scan)

*This is a technical baseline, not a legal conformance audit. It does not replace manual testing with assistive technology or legal advice.*
