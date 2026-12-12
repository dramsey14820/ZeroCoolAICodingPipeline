# Project Constitution

> Keep under ~500 tokens (currently ~480). Loaded into every local Ollama prompt.

## Stack & Targets
- **.NET**: .NET 10+ (LTS only), C# (`<Nullable>enable</Nullable>`, `-warnaserror`).
- **UI**: Shared RCL (`*.Shared.UI`) hosted by **Blazor Server** (`*.Web`) and **.NET MAUI Blazor Hybrid** (`*.Maui` for Windows + Android). No XAML feature screens.
- **Styling**: Pure **CSS Grid** & **CSS Flexbox** with `.razor.css` isolation, mobile-first. No Bootstrap/Tailwind unless requested.
- **Desktop**: Unpackaged Windows build (`WindowsPackageType=None`) for **WiX v7** MSI (`.agents/rules/wix-maui-packaging.md`); no MSIX-only APIs; set `WEBVIEW2_USER_DATA_FOLDER` in `Platforms/Windows/App.xaml.cs` & write user data to AppData.
- **Data & Tests**: SQL Server (Dapper parameterized SQL or EF Core `AsNoTracking()`). xUnit + FluentAssertions + NSubstitute (+ bUnit).

## Hard Constraints
- **Entry Point**: Explicit `public class Program` + `static void Main(string[] args)`. **No top-level statements.**
- **Boundaries**: Vertical slices (`Features/<Feature>/<Action>/`). Razor injects `I*Service` only—never DB or platform APIs.
- **Safety**: Parameterized SQL; propagate `CancellationToken`; never swallow exceptions or block async calls.
- **UI Fidelity**: When `.ai/ui/ui.config.json` has `enabled: true`, match reference via `.ai/ui/verify-ui.ps1` (literal `expected` values; no inline styles). Otherwise verify via `bUnit`.

## Token & Handoff Rules
- **Local Cap**: `num_ctx: 8192` default (`Tests` `8192`; `16384` UI Implement/Review; routing/fallbacks in `.ai/models.json`).
- **Context**: Only this file, active slice, target files, error/visual diff, `.ai/lessons.md`. Never dump the repo.
- **Gate**: `verify-slice.ps1` (build `-warnaserror` + test + CSS checks + UI visual gate) -> max 2 logic / 3 UI retries + 1 Expert Fix -> frontier. Pass-1 local -> Pass-2 frontier (Logic: Gemini; UI: Claude Opus 5.5).
