HUGO ?= hugo
PORT ?= 1313
PUBLIC_DIR ?= public
HUGO_FLAGS ?= --gc --minify --cleanDestinationDir
VERSION_FILE ?= VERSION
VERSION := $(shell cat $(VERSION_FILE) 2>/dev/null || echo 0.0.0)

.DEFAULT_GOAL := help

.PHONY: help serve serve-drafts build check clean version bump-patch bump-minor bump-major tag

help: ## Show available targets
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z0-9_-]+:.*## / {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

serve: ## Run local Hugo dev server
	$(HUGO) server --disableFastRender --port $(PORT)

serve-drafts: ## Run local Hugo dev server including drafts
	$(HUGO) server --buildDrafts --disableFastRender --port $(PORT)

build: ## Build production site into $(PUBLIC_DIR)
	$(HUGO) $(HUGO_FLAGS) --destination $(PUBLIC_DIR)

check: clean ## Clean, strictly build (--panicOnWarning), and verify output
	$(HUGO) $(HUGO_FLAGS) --panicOnWarning --destination $(PUBLIC_DIR)
	@test -f $(PUBLIC_DIR)/index.html
	@test -f $(PUBLIC_DIR)/ro/index.html
	@if grep -Rqi "andrei\.olar@" $(PUBLIC_DIR)/; then \
		echo "ERROR: plaintext email found in $(PUBLIC_DIR)/" >&2; \
		exit 1; \
	fi

clean: ## Remove generated build and cache artifacts
	rm -rf $(PUBLIC_DIR) resources/_gen .hugo_build.lock

version: ## Print current semantic version
	@echo $(VERSION)

bump-patch: ## Increment patch version (x.y.Z)
	@awk -F. '{printf "%d.%d.%d\n", $$1, $$2, $$3+1}' $(VERSION_FILE) > $(VERSION_FILE).tmp && mv $(VERSION_FILE).tmp $(VERSION_FILE)
	@cat $(VERSION_FILE)

bump-minor: ## Increment minor version (x.Y.0)
	@awk -F. '{printf "%d.%d.0\n", $$1, $$2+1}' $(VERSION_FILE) > $(VERSION_FILE).tmp && mv $(VERSION_FILE).tmp $(VERSION_FILE)
	@cat $(VERSION_FILE)

bump-major: ## Increment major version (X.0.0)
	@awk -F. '{printf "%d.0.0\n", $$1+1}' $(VERSION_FILE) > $(VERSION_FILE).tmp && mv $(VERSION_FILE).tmp $(VERSION_FILE)
	@cat $(VERSION_FILE)

tag: ## Create an annotated git tag for the current version (v$(VERSION))
	@if git rev-parse "v$(VERSION)" >/dev/null 2>&1; then \
		echo "Tag v$(VERSION) already exists" >&2; \
		exit 1; \
	fi
	git tag -a "v$(VERSION)" -m "Release v$(VERSION)"
