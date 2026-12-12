---
name: "YirfoHealthQueue"
description: "Material 3 design system for YirfoHealthQueue, a calm, trustworthy clinic appointment booking and live queue tracking app in Ouagadougou, Burkina Faso."
---

## Overview

YirfoHealthQueue is a Material 3 Android application for clinic appointment booking and real-time queue tracking in Ouagadougou, Burkina Faso. The interface is **trustworthy, calm, medical yet friendly, and uncluttered**—designed for patients waiting in bright sunlit courtyards or dim waiting rooms, as well as receptionists and doctors managing busy clinics.

- **Brand Personality:** Reliable, reassuring, clear, and accessible.
- **Logo:** A rounded teal square (`#0F766E`) containing a crisp white medical plus sign, paired with the wordmark **"Yirfo"** (dark neutral / off-white in dark mode) + **"HealthQueue"** (primary teal).
- **Language:** All UI copy is in **French**, using clear, direct, everyday terminology.

## Colors

The palette anchors on a calming medical **Teal** (`#0F766E` in light mode, `#2DD4BF` in dark mode) paired with a crisp, modern off-white background (`#F8FAFC`), pure white elevated cards (`#FFFFFF`), and clean neutral surfaces (`#F1F5F9` / `#EAEFF2`) in light mode, and deep slate-teal (`#0B1110` background with `#16201E` cards—never pure black `#000000`) in dark mode.

- **Primary:** Deep medical teal (`#0F766E` light / `#2DD4BF` dark) for primary actions, active navigation indicators, and brand identity.
- **Surfaces:** Modern professional off-white (`#F8FAFC`) in light mode with crisp pure white cards (`#FFFFFF`) and subtle slate-neutral containers (`#F1F5F9`, `#EAEFF2`), and deep slate-teal (`#0B1110`) in dark mode with elevated card surfaces (`#16201E`).
- **Status Colors (Queue & Appointments):** Always paired with an icon and a French label—never color alone:
  - **En attente** (Waiting): Amber (`#B45309` light / `#FBBF24` dark)
  - **Appelé** (Called): Green (`#15803D` light / `#4ADE80` dark)
  - **Terminé** (Done): Neutral Grey (`#475569` light / `#94A3B8` dark)
  - **Annulé** (Cancelled): Red (`#B91C1C` light / `#F87171` dark)

```yaml
colors:
  brand-teal: "#0F766E"
  brand-teal-dark: "#2DD4BF"
  light:
    primary: "#0F766E"
    on-primary: "#FFFFFF"
    primary-container: "#CCFBF1"
    on-primary-container: "#003733"
    secondary: "#466460"
    on-secondary: "#FFFFFF"
    secondary-container: "#D9E5E2"
    on-secondary-container: "#1E3532"
    tertiary: "#7F4025"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#FFDBCE"
    on-tertiary-container: "#370E00"
    error: "#B91C1C"
    on-error: "#FFFFFF"
    error-container: "#FEE2E2"
    on-error-container: "#7F1D1D"
    background: "#F8FAFC"
    on-background: "#181C1C"
    surface: "#F8FAFC"
    surface-dim: "#E2E8F0"
    surface-bright: "#FFFFFF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F4F7F9"
    surface-container: "#EEF2F5"
    surface-container-high: "#E2E8F0"
    surface-container-highest: "#CBD5E1"
    on-surface: "#181C1C"
    surface-variant: "#D9E5E2"
    on-surface-variant: "#434847"
    outline: "#6E7977"
    outline-variant: "#DCE4E2"
    inverse-surface: "#2D3130"
    inverse-on-surface: "#EEF1F0"
    inverse-primary: "#2DD4BF"
    status-waiting: "#B45309"
    on-status-waiting: "#FFFFFF"
    status-waiting-container: "#FEF3C7"
    on-status-waiting-container: "#78350F"
    status-called: "#15803D"
    on-status-called: "#FFFFFF"
    status-called-container: "#DCFCE7"
    on-status-called-container: "#14532D"
    status-done: "#475569"
    on-status-done: "#FFFFFF"
    status-done-container: "#F1F5F9"
    on-status-done-container: "#334155"
    status-cancelled: "#B91C1C"
    on-status-cancelled: "#FFFFFF"
    status-cancelled-container: "#FEE2E2"
    on-status-cancelled-container: "#7F1D1D"
  dark:
    primary: "#2DD4BF"
    on-primary: "#003733"
    primary-container: "#0F766E"
    on-primary-container: "#CCFBF1"
    secondary: "#ACCDC8"
    on-secondary: "#173532"
    secondary-container: "#283D3A"
    on-secondary-container: "#D9E5E2"
    tertiary: "#FFB598"
    on-tertiary: "#552007"
    tertiary-container: "#72361B"
    on-tertiary-container: "#FFDBCE"
    error: "#F87171"
    on-error: "#450A0A"
    error-container: "#7F1D1D"
    on-error-container: "#FEE2E2"
    background: "#0B1110"
    on-background: "#E2E8E7"
    surface: "#0B1110"
    surface-dim: "#0B1110"
    surface-bright: "#263330"
    surface-container-lowest: "#080D0C"
    surface-container-low: "#111917"
    surface-container: "#16201E"
    surface-container-high: "#1E2B28"
    surface-container-highest: "#273633"
    on-surface: "#E2E8E7"
    surface-variant: "#2E3D3A"
    on-surface-variant: "#B0BEBC"
    outline: "#7A8A88"
    outline-variant: "#2E3D3A"
    inverse-surface: "#E2E8E7"
    inverse-on-surface: "#181C1C"
    inverse-primary: "#0F766E"
    status-waiting: "#FBBF24"
    on-status-waiting: "#451A03"
    status-waiting-container: "#451A03"
    on-status-waiting-container: "#FDE68A"
    status-called: "#4ADE80"
    on-status-called: "#052E16"
    status-called-container: "#052E16"
    on-status-called-container: "#BBF7D0"
    status-done: "#94A3B8"
    on-status-done: "#0F172A"
    status-done-container: "#1E293B"
    on-status-done-container: "#E2E8F0"
    status-cancelled: "#F87171"
    on-status-cancelled: "#450A0A"
    status-cancelled-container: "#450A0A"
    on-status-cancelled-container: "#FECACA"
```

## Typography

YirfoHealthQueue uses **Inter** across all display, headline, title, body, and label roles for crisp legibility on Android screens and high readability in French. Queue position numbers use **tabular numerals** (`tabular-nums`) and bold weights (`700`–`800`) so patients can read their position at a glance.

```yaml
typography:
  display-lg:
    fontFamily: "Inter"
    fontSize: 48px
    fontWeight: 800
    lineHeight: 56px
    letterSpacing: -1px
  display-lg-mobile:
    fontFamily: "Inter"
    fontSize: 32px
    fontWeight: 800
    lineHeight: 40px
    letterSpacing: -0.5px
  headline-lg:
    fontFamily: "Inter"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Inter"
    fontSize: 22px
    fontWeight: 700
    lineHeight: 28px
    letterSpacing: 0px
  title-lg:
    fontFamily: "Inter"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  title-md:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0.1px
  body-lg:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0.15px
  body-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0.2px
  body-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.2px
  label-lg:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.4px
  label-sm:
    fontFamily: "Inter"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.5px
```

## Layout & Spacing

The Android mobile layout uses a **16dp (16px) page margin** and a strict **4px / 8px spacing scale**. Every interactive touch target has a minimum height/width of **48dp (48px)**, and primary action buttons are **56dp (56px)** tall for comfortable one-handed operation.

- **Patient Bottom Navigation:** Fixed 5-item Material 3 navigation bar: **Accueil**, **Cliniques**, **Rendez-vous**, **Historique**, **Profil**.
- **Data States:** Every data-driven screen supports 4 distinct states: Loading skeleton, Empty state, Error state with **"Réessayer"**, and Content.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  section: 32px
  page-margin: 16px
```

## Elevation & Depth

Hierarchy relies on **tonal surface contrast** paired with **soft, diffused shadows** on elevated cards, floating action buttons, and bottom sheets:
- **Light mode:** Cards sit on `#FFFFFF` (`surface-container-lowest`) over `#F8FAFC` (`background`) with a subtle `1px` border (`outline-variant` at low opacity) and soft ambient shadow (`0 2px 8px rgba(15, 118, 110, 0.06)`).
- **Dark mode:** Cards sit on `#16201E` (`surface-container`) over `#0B1110` (`background`) with a crisp `1px` `#2E3D3A` (`outline-variant`) hairline border for clear separation without harsh contrast.

## Shapes

YirfoHealthQueue uses friendly, approachable **Material 3 rounded corners**:
- **Cards & Bottom Sheets:** `16px` (`rounded-lg`) for cards; `24px` (`rounded-xl`) top corners for modal bottom sheets.
- **Buttons & Inputs:** `12px` (`rounded-md`) for inputs and secondary buttons; `16px` (`rounded-lg`) or pill (`9999px`) for primary 56px CTAs and status badges/chips.

```yaml
rounded:
  sm: 8px
  DEFAULT: 12px
  md: 12px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Motion is calm, reassuring, and purposeful—never flashy or distracting in a clinical setting.

```yaml
motion:
  state-change:
    duration: 150ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 250ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone of voice:** Calm, clear, respectful, and reassuring—written in natural **French** (`"Votre tour approche"`, `"C'est à vous"`, `"Réessayer"`).
- **Capitalisation:** Sentence case across all headings, buttons, navigation labels, and status badges (`"Prendre un ticket"`, `"En attente"`, `"Annuler le rendez-vous"`).
- **Terminology:** Consistent terms throughout: *Clinique*, *Médecin*, *Créneau*, *Rendez-vous*, *Ticket*, *Position dans la file*, *Attente estimée*.
- **Status & Errors:** Statuses always pair an icon with a French label. Every error state provides a clear explanation and a **"Réessayer"** action button.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
