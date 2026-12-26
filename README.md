<p align="center">
    <img src=".github/assets/logo.png" alt="Typesetter">
</p>
<p align="center">
    <img src="https://img.shields.io/github/license/typesetterio/typesetter-cli?labelColor=e7e5e4&color=292524" alt="License">
    <img src="https://img.shields.io/packagist/dm/typesetterio/typesetter-cli?labelColor=e7e5e4&color=292524" alt="Packagist">
    <img src="https://img.shields.io/github/actions/workflow/status/typesetterio/typesetter-cli/ci.yml?labelColor=e7e5e4&color=292524" alt="GitHub Workflow Status">
</p>
<p align="center">
    <img src=".github/assets/demo-pages.png" width="700" alt="Pages from the Typesetter demo book">
</p>

# Typesetter

Create ebooks, flyers, one-sheets and more from markdown! This command runs locally using PHP to convert your markdown into a PDF.

## Install

This requires PHP 8.4 or above.

This tool is meant to be part of the repository that you have your written content.  Because of that, you can install it into the local directory
with the following command.

`composer require typesetterio/typesetter-cli`

## Usage

Start a new project in the current directory:

`vendor/bin/typesetter init`

This writes `config.php`, a two chapter starter book in `content/` and `my-theme/theme.html`.

Generate the PDF:

`vendor/bin/typesetter generate`

| Option | Default | |
|---|---|---|
| `--config` | `config.php` | The config file. |
| `--output` | Slug of the title plus `.pdf` | The PDF file to write. |

Both paths are relative to the working directory.

### Docker

`docker run --rm -v "$PWD":/runtime ghcr.io/typesetterio/typesetter-cli generate`

The container runs as uid 1000. On Linux, to use a different user: `--user "$(id -u):$(id -g)"`.

To learn more, please check out the [documentation](https://typesetter.io). This details configuration, customization, themes and cover generation, observers, listeners and more.

## Development

Requires PHP 8.4 or newer, Composer, `make`, and Docker with Docker Compose. On macOS, `brew install php composer`.

Run `make` to list the available targets.

```sh
make install       # install dependencies
make ci            # every check: lint-github, lint-docker, lint-composer, code style, PHPStan, tests
make lint-fix      # apply the PHP code style fixes
make test-php tests/Feature
make test-php ARGS="tests/Feature --filter=testSuccessDefaultValues"
```

Passing arguments to `test-php`:

1. No flags: type the words as they are. `make test-php tests/Feature`
2. Any flag: put every argument in `ARGS="..."`. A word containing `=` or `$` and a value containing spaces go in `ARGS` too, with single quotes around the value that has the spaces. `make test-php ARGS="tests/Feature --filter=testSuccessDefaultValues"`
3. A command run often gets its own target: `make coverage`.

`docker build -t typesetter-cli .` builds the Docker image.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## Credits

This was heavily influenced by the [Ibis](https://github.com/themsaid/ibis) project but is a complete rewrite.

This package stands on the shoulders of giants like [MPDF](https://mpdf.github.io/), some parts of [Laravel](https://laravel.com) and also the [League Commonmark](https://commonmark.thephpleague.com/) library.

[Aaron Saray](https://aaronsaray.com) is the primary author and maintainer.
