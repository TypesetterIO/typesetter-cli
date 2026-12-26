# CLAUDE.md

`typesetterio/typesetter-cli`: a Laravel Zero console app (`bin: typesetter`, namespace `App\`) that turns a directory of Markdown into a PDF ebook by wrapping the library in `../typesetter`. User documentation is `../typesetter.io/docs.html`.

## Commands

Run every project command through `make`. `make help` lists the targets. A command needed regularly that has no target gets one added to the `Makefile`.

```sh
make install                  # composer install
make ci                       # lint-github, lint-docker, lint-composer, then the composer ci script (PHP CS Fixer check, PHPStan, PHPUnit)
make lint                     # lint-github (zizmor), lint-docker (hadolint), lint-composer (composer validate and audit), lint-php (PHP CS Fixer check)
make lint-fix                 # PHP CS Fixer rewrites files
make analyze                  # PHPStan
make test                     # test-php with no arguments
make test-php tests/Feature/InitCommandTest.php
make test-php ARGS="--filter=testSuccessDefaultValues"
make coverage                 # HTML report with path coverage in coverage/, needs Xdebug
```

Run `make ci` once, when a task is done. `make lint-github` and `make lint-docker` run zizmor and hadolint from the images pinned in `.tools/compose.yaml`, so they need Docker. zizmor runs offline unless `GH_TOKEN` is set. `make lint-composer` needs the network for `composer audit`. `make install` runs Composer with `-q`, which hides why an install failed: run `composer install` to see it.

Passing arguments to `test-php`:

1. No flags: type the words as they are. `make test-php tests/Feature/InitCommandTest.php`
2. Any flag: put every argument in `ARGS="..."`. A word containing `=` or `$` and a value containing spaces go in `ARGS` too, with single quotes around the value that has the spaces. `make test-php ARGS="tests/Feature/InitCommandTest.php --filter=testFoo"`
3. A command run often gets its own target: `make coverage`.

Run the app: `php typesetter init`, `php typesetter generate [--config=config.php] [--output=file.pdf]`. Both write into the current directory.

CI (`.github/workflows/ci.yml`): `qa` on PHP 8.5 with highest dependencies runs zizmor, hadolint, `composer validate --strict`, `composer audit`, phpcs, phpstan; `tests` runs PHPUnit on 8.4 and 8.5 with highest dependencies, 8.4 with lowest, and 8.5 with locked. `composer.lock` is committed and is what the Docker image installs; code must also work at the lower bounds in `composer.json`.

## Conventions

- PHP `^8.4`; `config.platform.php` is pinned to 8.4.1. Laravel Zero 13 (`laravel-zero/framework` and `laravel-zero/foundation`) is the source of every `Illuminate\` class.
- `declare(strict_types=1)` everywhere. PHP CS Fixer: PER-CS plus `declare_strict_types` and `no_unused_imports`, over `app`, `bootstrap`, `config`, `tests`, and `.php-cs-fixer.php`. The `typesetter` entry script is outside the finder.
- PHPStan level 10 with Larastan over `app` and `tests`, no baseline. `tests/stubs/InteractsWithConsole.stub` types `artisan()`. A finding for a state no real environment reaches gets an inline suppression with the identifier and a reason, never a guard: `// @phpstan-ignore argument.type (the stub ships with the application)`. No bare ignores.
- PHPUnit 13 is strict (`stopOnFailure`, `stopOnError`, `failOn*` for warnings, notices, deprecations, PHPUnit deprecations, risky, `beStrictAboutOutputDuringTests`). Only deprecations raised from `app` count.
- Tests cover this project's code, not vendor or library behavior.
- `CHANGELOG.md`: Keep a Changelog, no dates on version headings (`## [1.0.0]`). A user-visible change goes under `Unreleased` above `1.0.0`.

## Architecture

Two commands in `app/Commands/`, auto-discovered through `config/commands.php`:

- **`InitCommand`** copies the `stubs` disk into the cwd: `config.php`, `content-01-welcome.md` to `content/01-welcome.md`, `content-02-formatting.md` to `content/02-formatting.md`, `theme.html` to `my-theme/theme.html`. When `config.php` exists it prints an error, writes nothing, and exits 1.
- **`GenerateCommand`** registers a console progress listener for each of the library's twelve events, `require`s the config file, passes the returned array to `new Config(...)`, calls `Typesetter::generate()` (container-injected into `handle()`), and writes the PDF binary to `--output` or `<Str::slug(title)>.pdf`. A missing config file or a `--config` with no value (`App\Exceptions\ConfigException`) and the library's `InvalidConfigException` print the message as an error and exit 1. Any other exception propagates.

**Two path resolvers.** The commands do all file I/O through `Storage`: `config/filesystems.php` roots the `local` disk at `getcwd()` and the `stubs` disk at `stubs/`. The library resolves `theme`, `content`, and `content-extra` from the book's `config.php` against the process cwd with plain PHP file functions. Both agree in a real run and diverge under `Storage::fake()`.

**Environment and version.** `config/app.php` sets `env` to `production`, so the command list shows `generate` and `init`; Laravel Zero's development commands (`test`, `app:build`, `make:command`) need `--env=development`. `version` is `InstalledVersions::getPrettyVersion('typesetterio/typesetter-cli')`, the root package version Composer resolved.

**Entry script.** `typesetter` loads `vendor/autoload.php` next to itself, else `../../autoload.php`, which is its location when installed as a dependency and run as `vendor/bin/typesetter`.

**Distribution:**

- Packagist. `.gitattributes` `export-ignore` keeps tests, tooling config, `.tools`, `Makefile`, `CLAUDE.md`, and `Dockerfile` out of the dist archive.
- Docker (`Dockerfile`): a `php:8.5` CLI Alpine image pinned to a patch release, with gd and `memory_limit=-1`, `composer install --no-dev` from the lock through a bind-mounted Composer binary, user `typesetter` (uid 1000), workdir `/runtime`, entrypoint `php /app/typesetter`. The `VERSION` build arg becomes `COMPOSER_ROOT_VERSION`, which is what `--version` reports.
- `.github/workflows/docker.yml` builds amd64 and arm64 to `ghcr.io/typesetterio/typesetter-cli` with a provenance attestation. A pushed semver tag publishes `<version>`, `<major>.<minor>`, `latest`, and `sha-<short>` with `VERSION` set to the tag; a manual dispatch from a branch publishes `sha-<short>` with `VERSION` `dev-<branch>`.
- Dependabot updates Composer, GitHub Actions, Docker, and the `.tools/compose.yaml` images weekly, grouped. Dependency updates have a 3 day cooldown, set in `config.policy.cooldown.period` in `composer.json`, `default-days` in `.github/dependabot.yml`, and `days` in `.github/zizmor.yml`. A change to one means changing all three. Actions are pinned to commit SHAs.

## Tests

- Feature tests only (`tests/Feature/`), driving commands with `$this->artisan()`.
- `Storage::fake()` roots the `local` disk under `storage/framework/testing/disks/` (gitignored), which is not the cwd. A test config therefore points `theme` and `content` at absolute paths with `__DIR__`, or the test calls `chdir()`. `GenerateCommandTest` restores the cwd in `tearDown()`.
- `tests/data/default/` is a minimal book (`theme.html`, `content/01.md`) for the empty-config case, where the library defaults `theme` and `content` to `.`. `tests/data/cover.jpg` is the cover image fixture.
- `InitCommandTest` fakes the `stubs` disk; `testGeneratesFromInitFiles` runs `init` then `generate` against the real stubs.

## Cross-repo contract

A book's `config.php` is `require`d and passed straight to `../typesetter/src/Config.php`, which rejects unknown keys. These are shared with `../typesetter` and `../typesetter.io/docs.html`, and a change to one means checking all of them:

- `stubs/config.php`: config keys and the bundled observer classes (`DefaultMarkdownConfiguration`, `FirstElementInChapterCssClass`, `BreakToPageBreak`, `Credits` in `../typesetter/src/Observers/`).
- `stubs/theme.html` and the stub chapters: the theme file name `theme.html` and the hooks the library emits (`.chapter-beginning`, `.credits-box`, `pre`, `hl-*`).
- `GenerateCommand::registerListeners()`: one listener per class in `../typesetter/src/Events/`. `testSuccessDefaultValues` asserts the progress lines.
- `GenerateCommand` catches `Typesetterio\Typesetter\Exceptions\InvalidConfigException`; `testFailsOnInvalidConfig` asserts the library's `Unknown config key(s)` message.
- `README.md` and `../typesetter.io/docs.html`: install command, `init` output, `--config` and `--output`, the Docker command and uid.
- `composer.json` requires `typesetterio/typesetter` `^1.0`; the lock has 1.0.0.
