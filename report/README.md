# Report (LaTeX)

The written report of the project. It is plain LaTeX, compiled with `latexmk`, either with a local TeX
installation or inside a Docker container, so nobody needs to install anything else.

```
report/
├── main.tex              # start here: title page data and the list of chapters
├── preamble.tex          # packages, page layout, macros (\todo, \code, \col, \pkg, \ui)
├── frontmatter/          # titlepage.tex
├── chapters/             # one .tex file per chapter:
│   ├── 00_abstract                   01_introduction     02_data
│   ├── 03_method                     04_results          05_dashboard
│   ├── 06_conclusions_limitations    07_team_ai_usage    A_appendix
├── figures/              # images used in the report (PDF for plots, PNG for screenshots)
├── bibliography/         # references.bib
├── .latexmkrc            # latexmk settings (everything generated goes to build/)
├── build.ps1 / build.sh  # build scripts for Windows / Linux, macOS, Git Bash
└── build/                # generated, ignored by Git; the PDF is build/main.pdf
```

Whatever way you build, the result is **`report/build/main.pdf`**.

## Who writes what

| Chapter | File | Written by |
|---|---|---|
| 1. Introduction | `01_introduction.tex` | _TBD_ |
| 2. Data | `02_data.tex` | each part its own source and processing paragraphs; D the shared data and folders |
| 3. Method | `03_method.tex` | _TBD_ |
| 4. Results | `04_results.tex` | each part its own subsection |
| 5. Dashboard | `05_dashboard.tex` | D |
| 6. Conclusions and limitations | `06_conclusions_limitations.tex` | _TBD_ |
| 7. Team and AI usage | `07_team_ai_usage.tex` | everyone (one line per member, own LLM links) |
| Abstract | `00_abstract.tex` | last, once the results are in |
| Appendix | `A_appendix.tex` | D |

To avoid merge conflicts, edit only your own subsections and open a pull request as for the code.

## Building the PDF

Pick one of the two options. Run every command from the `report/` folder.

### Option 1: Docker (no LaTeX installation needed)

1. Install [Docker Desktop](https://www.docker.com/products/docker-desktop/) and start it. Check that the
   engine runs:

   ```
   docker info
   ```

   An error such as `failed to connect to the docker API` means Docker Desktop is not started.

2. Run the build script. The first time it downloads the `texlive/texlive` image, which is several GB,
   so be patient; the next builds take seconds.

   ```powershell
   # Windows PowerShell
   cd report
   .\build.ps1
   ```

   ```bash
   # Linux, macOS, Git Bash
   cd report
   ./build.sh
   ```

   If PowerShell refuses to run scripts, allow local scripts once with
   `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

3. The scripts just call Docker for you. The same command by hand mounts `report/` into the container as
   `/doc` and runs `latexmk` there:

   ```powershell
   # Windows PowerShell
   docker run --rm -v "${PWD}:/doc" -w /doc texlive/texlive:latest latexmk main.tex
   ```

   ```bash
   # Linux, macOS
   docker run --rm -v "$PWD:/doc" -w /doc texlive/texlive:latest latexmk main.tex

   # Git Bash on Windows: prefix with MSYS_NO_PATHCONV=1
   MSYS_NO_PATHCONV=1 docker run --rm -v "$PWD:/doc" -w /doc texlive/texlive:latest latexmk main.tex
   ```

4. To look around or debug, open a shell in the container:

   ```powershell
   docker run -it --rm -v "${PWD}:/doc" -w /doc texlive/texlive:latest bash
   # then, inside:
   latexmk main.tex     # build
   latexmk -C           # remove everything generated
   exit
   ```

   The container is thrown away on exit (`--rm`), but your files stay: they are in your `report/` folder.

### Option 2: a local LaTeX installation

With TeX Live or MiKTeX installed and `latexmk` on your `PATH`, the build scripts use it directly instead
of Docker. You can also run it yourself:

```
latexmk main.tex
```

Editors that understand `.latexmkrc` (for example VS Code with LaTeX Workshop) put the output in `build/`
as well.

### Removing the build output

```powershell
.\build.ps1 -Clean    # Windows
./build.sh clean      # Linux, macOS, Git Bash
```

Both delete the `build/` folder; the next build starts from scratch.

## When the build fails

| Symptom | What to do |
|---|---|
| `failed to connect to the docker API` | Start Docker Desktop and wait until it says the engine is running. |
| LaTeX error, no PDF | Open `build/main.log` and search for lines starting with `!` or for `.tex:<line>:` (file and line of the error). |
| `??` in place of a reference or a citation number | Usually gone after the build finishes. If not, clean (`-Clean` / `clean`) and build again. |
| `Citation '...' undefined` | The key is not in `bibliography/references.bib`, or it is spelled differently. |
| `File '....png' not found` | Put the image in `figures/` and give only its name, without folder or extension. |
| `_` or `&` breaks the build | Escape them in text (`\_`, `\&`), or use `\code{...}` / `\col{...}` and escape inside too. |
| `build/` owned by root (Linux) | Docker created it: `sudo chown -R "$USER" build`. |
| Empty folder or `Mount denied` in the container (Windows) | In Docker Desktop, Settings, Resources, File sharing, share the drive that holds the project. |

## Writing conventions

- **English**, like the rest of the project.
- **One chapter per file** in `chapters/`. A new chapter must also be added to `main.tex`. Chapters are
  included with `\input`, so they do not start on a new page.
- **Open points:** write `\todo{...}`; it shows up in red in the PDF. Before submitting, search the
  chapters for `TODO`: there must be none left.
- **Numbers:** every number in the report must be the one shown in the dashboard. Take it from the
  pipeline output (for example `headline_event.rds`), never retype it from a chart.
- **Figures:** export plots to `report/figures/` (PDF for charts, PNG for dashboard screenshots), with a
  name that says what they show (`validations_summer_2025.pdf`). Include them by name only:
  `\includegraphics{validations_summer_2025}`. Use the same colours as the app (`utils_theme.R`).
- **References inside the report:** labels start with `sec:`, `fig:`, `tab:` or `eq:`; refer to them with
  `\cref{...}`, which writes "Figure 2", "Section 3" for you.
- **Citations:** every source in `docs/SOURCES.md` and `docs/sources_<part>.md` that the report uses gets
  an entry in `bibliography/references.bib`; cite it with `\cite{key}`.
- **Macros** (in `preamble.tex`): `\code{file.R}` for files and functions, `\col{day_type}` for columns,
  `\pkg{shiny}` for R packages, `\ui{Overview}` for tabs and controls of the dashboard, `\idf{}` for
  Île-de-France, `30\degC` for temperatures.
- **Commit the sources only.** `build/` and all LaTeX by-products are ignored by Git; never commit the PDF.
- Title, authors, course, year, repository and dashboard links are set at the top of `main.tex`.
