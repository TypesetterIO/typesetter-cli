# Task runner for typesetter-cli development.
# Run "make" or "make help" for the target list.

SHELL := /bin/sh
.DEFAULT_GOAL := help

COMPOSER ?= composer
WORKFLOW = .github/workflows/ci.yml
# act's runner image for the workflow's ubuntu-latest jobs. shivammathur/node is
# the image setup-php documents for act; 2604 is Ubuntu 26.04, which GitHub's
# ubuntu-latest points to. The tag is rebuilt daily, so the digest pins one build.
ACT_IMAGE = ubuntu-latest=shivammathur/node:2604@sha256:e920509e9b652535e6505ece5a9ee6ed30afd964615ea0bbf54ced5425fbd206

# Positional arguments. When the first goal is a passthrough target, the words
# after it become ARGS: "make test-php tests/Feature" runs phpunit with ARGS=tests/Feature.
# In that mode the targets inside the "ifndef PASSTHRU" blocks are undefined
# and every extra word resolves to the no-op match-anything rule, so
# "make test-php lint" never reaches the lint target. After --, a --flag=value
# word reaches make as a variable assignment and is read back from MAKEOVERRIDES.
PASSTHRU_TARGETS := test-php
PASSTHRU         := $(filter $(firstword $(MAKECMDGOALS)),$(PASSTHRU_TARGETS))

ifdef PASSTHRU
POSITIONAL := $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS))
EATEN_FLAG := $(filter-out --,$(firstword $(MAKEFLAGS)))

ifeq ($(MAKELEVEL),0)
ifneq ($(POSITIONAL),)
ifneq ($(EATEN_FLAG),)
ifeq ($(findstring =,$(EATEN_FLAG)),)
$(error make took "-$(EATEN_FLAG)" as its own option. Put -- before the arguments: make $(PASSTHRU) -- ...)
endif
endif
endif
endif

ARGS := $(strip $(POSITIONAL) $(filter --%,$(MAKEOVERRIDES)))

.PHONY: _force
_force:

Makefile: ;

%: _force
	@:
endif

ifndef PASSTHRU

##@ Help

.PHONY: help
help: ## List the available targets
	@awk 'BEGIN {FS = ":.*## "} \
		/^##@ / { printf "\n%s\n", substr($$0, 5); next } \
		/^[a-zA-Z0-9_-]+:.*## / { printf "  %-16s %s\n", $$1, $$2 }' \
		$(MAKEFILE_LIST)

##@ Setup

.PHONY: install
install: ## Install the Composer dependencies
	$(COMPOSER) install --no-progress --no-ansi --prefer-dist

##@ Checks

.PHONY: lint
lint: lint-github lint-docker lint-php ## Every style and lint check, changing no files

.PHONY: lint-github
lint-github: ## Audit the GitHub Actions workflows and Dependabot config
	$(COMPOSER) zizmor

.PHONY: lint-docker
lint-docker: ## Lint the Dockerfile
	$(COMPOSER) hadolint

.PHONY: lint-php
lint-php: ## Check the PHP code style, changing no files
	$(COMPOSER) phpcs

.PHONY: lint-fix
lint-fix: ## Apply the PHP code style fixes
	$(COMPOSER) phpcs-fix

.PHONY: analyze
analyze: ## Static analysis of app and tests
	$(COMPOSER) phpstan -- --no-progress

##@ Tests

.PHONY: test
test: test-php ## Run the test suite

endif

.PHONY: test-php
test-php: ## Run the PHP tests: make test-php tests/Feature | make test-php -- --filter=testSuccessDefaultValues
	$(COMPOSER) test -- --no-progress $(ARGS)

ifndef PASSTHRU

.PHONY: coverage
coverage: ## HTML coverage report with path coverage in coverage/ (needs Xdebug)
	$(COMPOSER) coverage

##@ CI

.PHONY: ci
ci: ## Every check: lint-github, lint-docker, lint-php, analyze, test, in order
	$(COMPOSER) ci

.PHONY: ci-workflow
ci-workflow: ## Run the GitHub CI workflow in Docker with act: make ci-workflow | make ci-workflow PHP_VERSION=8.4
	act workflow_dispatch -W $(WORKFLOW) -P $(ACT_IMAGE) $(if $(PHP_VERSION),--matrix php:$(PHP_VERSION))

endif
