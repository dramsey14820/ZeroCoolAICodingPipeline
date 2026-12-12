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
- **Boundaries**: Vertical slices (`Features/<Feature>/<Action>/`). Razor injects `I*Service` only—never direct DB or platform APIs.
- **Safety**: Parameterized queries; propagate `CancellationToken`; never swallow exceptions or block async calls.
- **UI Fidelity *(when reference website enabled)***: When `.ai/ui/ui.config.json` has `enabled: true`, UI slices match the reference site via `.ai/ui/verify-ui.ps1` (`expected` values copied literally; no inline styles). Without a reference site, skip visual comparison and verify via `bUnit`.

## Token & Handoff Rules
- **Local Cap**: Ollama `num_ctx: 8192` total (routing in `.ai/models.json`).
- **Context**: Only this file, active slice, target files, failing output/UI diff, `.ai/lessons.md`. Never dump the repo.
- **Gate**: Max 2 local fix retries -> escalate to Gemini. `dotnet build -warnaserror` + `dotnet test` -> Pass-1 local -> Pass-2 Gemini `git diff --staged`.
