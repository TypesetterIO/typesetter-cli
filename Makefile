# Task runner for typesetter-cli development.
# Run "make" or "make help" for the target list.

SHELL := /bin/sh
.DEFAULT_GOAL := help

COMPOSER ?= composer

# Positional arguments. When the first goal is a passthrough target, the words
# after it become ARGS: "make test-php tests/Feature" runs phpunit with ARGS=tests/Feature.
# In that mode the targets inside the "ifndef PASSTHRU" blocks are undefined
# and every extra word resolves to the no-op match-anything rule, so
# "make test-php lint" never reaches the lint target. A name=value word,
# --flag=value after -- included, stays with make as a variable and never
# reaches the CLI, so one whose name is not in PASSTHRU_VARS stops the run.
# ARGS="..." replaces the positional words, so giving both stops the run.
# A word that names another passthrough target would run that target too, so
# it stops the run.
PASSTHRU_TARGETS := test-php
PASSTHRU_VARS    := ARGS
PASSTHRU         := $(filter $(firstword $(MAKECMDGOALS)),$(PASSTHRU_TARGETS))

ifdef PASSTHRU
POSITIONAL := $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS))
EATEN_FLAG := $(filter-out --,$(firstword $(MAKEFLAGS)))
# The name in front of = or := in each word of the command-line variables, then
# the first of those names that is a command-line variable and is not in
# PASSTHRU_VARS. The origin test skips the pieces of a value that contains spaces.
OVERRIDE_NAMES := $(foreach PASSTHRU_WORD,$(MAKEOVERRIDES),$(firstword $(subst =, ,$(subst :=,=,$(PASSTHRU_WORD)))))
EATEN_VAR      := $(firstword $(foreach PASSTHRU_WORD,$(filter-out $(PASSTHRU_VARS),$(OVERRIDE_NAMES)),$(if $(filter command,$(firstword $(origin $(PASSTHRU_WORD)))),$(PASSTHRU_WORD))))

ifeq ($(MAKELEVEL),0)
ifneq ($(POSITIONAL),)
ifeq ($(origin ARGS),command line)
$(error ARGS replaces the words after "$(PASSTHRU)", so "$(POSITIONAL)" would be dropped. Put every argument inside ARGS)
endif
ifneq ($(filter $(PASSTHRU_TARGETS),$(POSITIONAL)),)
$(error "$(firstword $(filter $(PASSTHRU_TARGETS),$(POSITIONAL)))" is a target of its own and would run too. Pass the arguments in ARGS: make $(PASSTHRU) ARGS="<arguments>")
endif
ifneq ($(EATEN_FLAG),)
ifeq ($(findstring =,$(EATEN_FLAG)),)
$(error make took "$(patsubst ---%,--%,-$(EATEN_FLAG))" as its own option. Pass every argument inside ARGS: make $(PASSTHRU) ARGS="<arguments>")
endif
endif
endif
ifneq ($(EATEN_VAR),)
$(error make took "$(EATEN_VAR)=$(value $(EATEN_VAR))" as a variable of its own. Pass it inside ARGS: make $(PASSTHRU) ARGS="<arguments>")
endif
endif

ARGS := $(POSITIONAL)

.PHONY: _force
_force:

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
	$(COMPOSER) install -q --no-ansi --prefer-dist

##@ Checks

.PHONY: ci
ci: lint-github lint-docker lint-composer ## Every check: lint-github, lint-docker, lint-composer, composer ci (phpcs, phpstan, test), in order
	$(COMPOSER) ci

.PHONY: lint
lint: lint-github lint-docker lint-composer lint-php ## Every lint check, changing no files

.PHONY: lint-github
lint-github: ## Audit the GitHub Actions workflows and Dependabot config
	docker compose --progress quiet -f .tools/compose.yaml run --rm zizmor --quiet .

.PHONY: lint-docker
lint-docker: ## Lint the Dockerfile
	docker compose --progress quiet -f .tools/compose.yaml run --rm hadolint --no-color Dockerfile

.PHONY: lint-composer
lint-composer: ## Validate composer.json and audit the dependencies (needs a network)
	$(COMPOSER) validate --strict --no-ansi
	$(COMPOSER) audit --no-ansi

.PHONY: lint-php
lint-php: ## PHP style check, changing no files
	$(COMPOSER) phpcs -- -n --format=txt

.PHONY: lint-fix
lint-fix: ## Apply the PHP style fixes
	$(COMPOSER) phpcs-fix -- -n --format=txt

.PHONY: analyze
analyze: ## Static analysis
	$(COMPOSER) phpstan -- --no-progress --error-format=raw

endif

##@ Tests

.PHONY: test-php
test-php: ## Run the PHP tests: make test-php tests/Feature | make test-php ARGS="--filter=testSuccessDefaultValues"
	$(COMPOSER) test -- --no-progress $(ARGS)

ifndef PASSTHRU

.PHONY: test
test: test-php ## Every test suite

.PHONY: coverage
coverage: ## HTML coverage report in coverage/ (needs Xdebug)
	$(COMPOSER) coverage

endif
