# Contributing to Football Club

Thank you for your interest in contributing to **Football Club** (`https://github.com/TheHasCraft/Football-Club-PES2017`)! Community contributions — from new UI translations and Live TV watermark styles to bug fixes and pipeline improvements — are very welcome.

## Strict Legal & Pure-CPK Rules

Before submitting any Pull Request, please observe these non-negotiable rules:

1. **No copyrighted vanilla game files:** Never commit original Konami PES 2017 binaries (`PES2017.exe`, `Data\dt*.cpk`, `workspace\vanilla_backup\`, `workspace\staging\`, or compiled `.cpk` outputs).
2. **No third-party patches:** Never commit files extracted from third-party patches such as T99 Patch, Stadium Packs, Kit Packs, or Face Packs.
3. **Pure-CPK only:** All in-game modifications must compile cleanly into `FootballClub_UI_Mod.cpk` without modifying `PES2017.exe` or `Data\`.

## Great Ways to Contribute

- **Add a new UI language:** Add a translation dictionary to `src/FootballClubStudio.App/Localization/Loc.cs` (e.g., Spanish `es`, Portuguese `pt-BR`, Arabic `ar`, French `fr`, Turkish `tr`) and wire it into the TitleBar dropdown in `MainWindow.xaml`.
- **Add Live TV watermark styles:** Extend `InGamePreviewRenderer.AllTvBugOptions`, `pipeline/compose_fc_broadcast_pkgA.ps1`, and `pipeline/patch_fc_stacked_scoreboard.js`.
- **Improve Studio UI / UX:** Keep all WPF views faithful to the `shadcn/ui` Monochrome Zinc Dark aesthetic (`#09090B` background, `#FAFAFA` primary CTA, zero emojis, zero binary jargon).
- **Bug fixes & tests:** Add or expand xUnit tests in `src/FootballClubStudio.Tests/CoreEngineTests.cs`.
- **Documentation:** Improve guides in `docs/` or translate documentation.

## Development Setup

### Prerequisites
- Windows 10/11 (64-bit)
- [.NET 8 SDK](https://dotnet.microsoft.com/download/dotnet/8.0)
- [Node.js v18+](https://nodejs.org/) and [FFmpeg](https://ffmpeg.org/) (for pipeline scripts & video encoding)

### Workflow (Fork & Pull Request)

1. **Fork** the repository on GitHub and clone your fork locally:
   ```powershell
   git clone https://github.com/<your-username>/Football-Club-PES2017.git
   cd Football-Club-PES2017
   ```
2. **Create a focused feature/fix branch** from `main`:
   ```powershell
   git checkout -b feat/my-improvement
   # Naming conventions: feat/..., fix/..., i18n/..., docs/..., refactor/...
   ```
3. **Follow formatting rules:** Respect `.editorconfig` (4 spaces for C#, 2 spaces for XAML/JS/JSON/PS1, UTF-8).
4. **Build and run all checks locally** before opening a PR:
   ```powershell
   # 1) Release build (must have 0 warnings, 0 errors)
   dotnet build .\src\FootballClubStudio.sln -c Release

   # 2) Unit test suite (all tests must pass)
   dotnet test .\src\FootballClubStudio.sln -c Release --no-build

   # 3) Validate JavaScript syntax if you touched pipeline/*.js
   Get-ChildItem .\pipeline -Recurse -Filter *.js | ForEach-Object { node --check $_.FullName }
   ```
5. **Commit & push** to your fork, then open a **Pull Request** against `TheHasCraft/Football-Club-PES2017:main` filling out the PR template (include before/after screenshots for any UI change).

## Code Review Process

- GitHub Actions (`build-and-test`) automatically builds the solution, runs all xUnit tests, and checks all `pipeline/` scripts on every Pull Request.
- Maintainers will review your PR and either approve & merge or leave constructive feedback.
- Please follow our [Code of Conduct](CODE_OF_CONDUCT.md) in all issues and Pull Request discussions.
