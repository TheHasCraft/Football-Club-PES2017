## Summary
<!-- Briefly describe what this Pull Request adds, fixes, or improves -->

## Related Issue
<!-- Link any related issue, e.g. Fixes #12 (or leave blank if none) -->

## Type of Change
- [ ] Bug fix (non-breaking change fixing an issue)
- [ ] New feature (Studio UI, Live TV style, Broadcast Pack enhancement, etc.)
- [ ] Localization / Translation (`Loc.cs`, `README.*.md`)
- [ ] Pipeline / Binary Engine improvement (`pipeline/`, `FootballClubStudio.Core`)
- [ ] Documentation (`docs/`, `README.md`)

## Screenshots (Required for UI Changes)
<!-- Attach before/after screenshots if you modified any WPF XAML view or in-game visual -->

## Verification Checklist
- [ ] `dotnet build .\src\FootballClubStudio.sln -c Release` succeeds with **0 warnings, 0 errors**
- [ ] `dotnet test .\src\FootballClubStudio.sln -c Release` passes all tests
- [ ] Modified `pipeline/*.js` / `*.ps1` scripts validated with zero syntax errors
- [ ] **Legal check:** Confirmed NO original Konami game files, NO compiled `.cpk` outputs, and NO third-party patch files (e.g. T99 Patch) are committed
- [ ] Followed `.editorconfig` formatting and `shadcn/ui` Monochrome Zinc Dark design guidelines (if UI change)
