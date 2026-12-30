# cp-tools

<!-- FUTURE cp-tools LOGO -->
<h1 align="center">
    <img src=".github/static/cpp-logo.png" alt="Competitive programming Tools Logo" width="200">
</h1>

<p align='center'>
    <img src='https://travis-ci.org/edsomjr/competitive-problems-tools.svg?branch=master'>
    <img src='https://img.shields.io/badge/License-GPLv3-blue.svg'>
    <img src='https://img.shields.io/badge/PRs-welcome-brightgreen.svg?style=flat-square'>
</p>

<p align="center">
  <a href="#about">About</a> •
  <a href="#cp-tools2-bash-port">cp-tools2 (Bash)</a> •
  <a href="#installation">Installation</a> •
  <a href="#basic-usage">Basic usage</a> •
  <a href="#tests">Tests</a> •
  <a href="#legacy-c-version">Legacy C++ version</a>
</p>

<br>

## About
Format, test and pack competitive programming problems.

## cp-tools2 (Bash port)

`cp-tools2` is the modular Bash port of `cp-tools`, organized into:

- `cp-tools2` — main entry point (CLI dispatch, global options, help, version).
- `bash/lib/` — shared libraries (`common.sh`, `cli.sh`, `message.sh`, `fs.sh`, `config.sh`, `build.sh`, `task.sh`, `latex.sh`).
- `bash/commands/` — one module per command (`init.sh`, `clean.sh`, `check.sh`, `gentex.sh`, `genpdf.sh`, `judge.sh`).
- `scripts/cp-tools2-completion.sh` — Bash tab completion for commands, flags, option values (`--lang`, `--class`), directories, and solution files.
- `scripts/install.sh` — installer/uninstaller with support for custom prefixes and development symlinks.

### Dependencies

- Bash 4+ (tested on Bash 5.2)
- `jq` (for parsing `config.json`)
- GNU coreutils (`cp`, `mkdir`, `rm`, `find`, `diff`, `timeout`, `date`)
- `g++` / `gcc`
- Python 3
- OpenJDK (`javac` / `java`)
- `pdflatex` (for `genpdf`)
- `/usr/bin/time` (optional; used by `judge` to measure peak RSS memory)

## Installation

Install globally into `/usr/local`:

```bash
sudo ./scripts/install.sh
```

Or install for the current user (no `sudo` required):

```bash
./scripts/install.sh --prefix "$HOME/.local"
```

Useful installer options:

```bash
# Symlink directly to this repository (useful during development)
./scripts/install.sh --prefix "$HOME/.local" --dev

# Preview actions without making changes
./scripts/install.sh --dry-run

# Uninstall
sudo ./scripts/install.sh --uninstall
./scripts/install.sh --prefix "$HOME/.local" --uninstall
```

### Tab completion

After installing, open a new terminal or load the completion script manually:

```bash
# Directly from the repository
source scripts/cp-tools2-completion.sh

# Or from a system-wide installation
source /etc/bash_completion.d/cp-tools2-completion.sh
```

## Features

<!-- FEATURES THAT ARE ALREADY PRESENT -->
- [x] Initializes problem template directories (`init`)
- [x] Cleans generated build/temp and intermediate files (`clean`)
- [x] Validates validator, checker, test inputs, and solutions (`check`)
- [x] Generates problem and tutorial LaTeX / PDF files (`gentex`, `genpdf`)
- [x] Judges solutions against all test sets with time/memory profiling (`judge`)
- [ ] Integration with Polygon
- [ ] Integration with MOJ
- [ ] Support for interactive questions

## Basic usage

Create a basic problem template in the current directory (or pass `-o <dir>`):

```bash
cp-tools2 init
cp-tools2 init -o my-problem
```

Remove auto-generated files (`.cp-build`, `.cp-tmp`, `*.class`, `*.bak`):

```bash
cp-tools2 clean
cp-tools2 clean -w my-problem
```

Verify problem tools, test inputs, and expected solution verdicts:

```bash
cp-tools2 check          # runs all checks (same as -a / --all)
cp-tools2 check -v       # validator only
cp-tools2 check -c       # checker only
cp-tools2 check -t       # test inputs only
cp-tools2 check -s       # solutions only
cp-tools2 check -vt      # grouped flags are supported
```

Generate LaTeX or PDF versions of the statement or tutorial:

```bash
cp-tools2 gentex -l                                  # list available document classes
cp-tools2 gentex -g en_US -c cp_classic -b B         # problem LaTeX to stdout
cp-tools2 gentex -t -o tutorial.tex                  # tutorial LaTeX to file
cp-tools2 genpdf                                     # problem.pdf
cp-tools2 genpdf -t -o tutorial.pdf --no-author      # tutorial PDF without author
```

Judge a solution against all test sets:

```bash
cp-tools2 judge solutions/solution.cpp
cp-tools2 judge solutions/AC.java
cp-tools2 judge solutions/ac.py
```

`judge` exit codes: `0` (AC), `51` (PE), `52` (WA), `53` (TLE), `54` (MLE), `55` (RTE), `56` (UNDEF), `57` (CE).

For more information on any command, pass `-h` or `--help`:

```bash
cp-tools2 --help
cp-tools2 <command> --help
```

## Tests

Run the full Bash test suite (no external test framework required):

```bash
./tests/bash/run_tests.sh
```

Or run specific suites:

```bash
./tests/bash/run_tests.sh init clean
./tests/bash/run_tests.sh check judge
./tests/bash/run_tests.sh gentex genpdf
./tests/bash/run_tests.sh cptools2 completion
```

## Legacy C++ version

The original C++17 implementation (`cp-tools`) is still present in `src/`, `include/`, and `tests/`.

Build and test it with:

```bash
make
./cp-run_tests
```

Install / uninstall it with `make install` / `make uninstall`.

## Technologies

- Bash
- LaTeX
- C++17 (legacy `cp-tools`)
