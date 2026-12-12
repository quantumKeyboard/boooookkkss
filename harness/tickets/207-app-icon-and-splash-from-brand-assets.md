---
id: 207
title: "App icon and splash from brand assets"
phase: 2
type: feature
status: todo
labels: [app, design]
milestone: M2
blocked_by: [201, 206]
features: [F-DS-05]
modules: []
---

# 207 · App icon and splash from brand assets

## Goal
boooookkkss branding on both platforms.

## Read first
- app/assets/brand/
- docs/DESIGN.md §6.1

## Tasks
- [ ] Generate Android adaptive icon + Windows .ico from the brand PNG (vetted package such as flutter_launcher_icons, or a script).
- [ ] Splash on `ink` background with the logo.

## Acceptance
- Windows build and APK show the new icon.

## Verify
```bash
cd app && flutter build windows --debug && flutter build apk --debug
```
