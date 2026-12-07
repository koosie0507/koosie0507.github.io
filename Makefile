HUGO ?= go tool hugo
PORT ?= 1313
PUBLIC_DIR ?= public
HUGO_FLAGS ?= --gc --minify --cleanDestinationDir
VERSION_FILE ?= VERSION
VERSION := $(shell tr -d '[:space:]' < $(VERSION_FILE) 2>/dev/null || echo 0.0.0)
SECTION ?= posts
LANGUAGES ?= en ro
DEFAULT_LANG ?= $(firstword $(LANGUAGES))
BUMP_KIND := $(or $(VERSION_COMPONENT),patch)

.DEFAULT_GOAL := help

.PHONY: help bootstrap hooks .check-deps .check-pre-commit \
        serve serve-drafts build check clean \
        version .bump-version bump-major bump-minor bump-patch new-tag re-tag \
        new-post drafts publish-post

help: ## Show available targets
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z0-9_-]+:.*## / {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

.check-deps:
	@command -v git >/dev/null 2>&1 || { echo "Error: 'git' is not installed or not in PATH." >&2; exit 1; }
	@command -v go >/dev/null 2>&1 || { echo "Error: 'go' is not installed or not in PATH." >&2; exit 1; }

.check-pre-commit:
	@command -v pre-commit >/dev/null 2>&1 || { echo "Error: 'pre-commit' is not installed or not in PATH." >&2; exit 1; }

hooks: .check-deps .check-pre-commit ## Install git pre-commit and pre-push hooks
	pre-commit install

bootstrap: .check-deps ## Download pinned Go tools (Hugo) and install git hooks if available
	go mod download
	@$(HUGO) version
	@if command -v pre-commit >/dev/null 2>&1; then \
		pre-commit install; \
	else \
		echo "Warning: 'pre-commit' not found; skipping git hook installation." >&2; \
	fi

serve: .check-deps ## Run local Hugo dev server
	$(HUGO) server --disableFastRender --port $(PORT)

serve-drafts: .check-deps ## Run local Hugo dev server including drafts
	$(HUGO) server --buildDrafts --disableFastRender --port $(PORT)

build: .check-deps ## Build production site into $(PUBLIC_DIR)
	$(HUGO) $(HUGO_FLAGS) --destination $(PUBLIC_DIR)

check: .check-deps clean ## Clean, strictly build (--panicOnWarning), and verify output
	$(HUGO) $(HUGO_FLAGS) --panicOnWarning --destination $(PUBLIC_DIR)
	@test -f $(PUBLIC_DIR)/index.html
	@for lang in $(filter-out $(DEFAULT_LANG),$(LANGUAGES)); do \
		test -f $(PUBLIC_DIR)/$$lang/index.html; \
	done
	@if grep -Rqi "andrei\.olar@" $(PUBLIC_DIR)/; then \
		echo "ERROR: plaintext email found in $(PUBLIC_DIR)/" >&2; \
		exit 1; \
	fi

clean: ## Remove generated build and cache artifacts
	rm -rf $(PUBLIC_DIR) resources/_gen .hugo_build.lock

version: ## Print current semantic version
	@echo $(VERSION)

.bump-version: .check-deps
	@case "$(BUMP_KIND)" in major|minor|patch) ;; *) echo "Invalid BUMP_KIND='$(BUMP_KIND)' (expected major, minor, or patch)" >&2; exit 1;; esac
	@test -f "$(VERSION_FILE)" || { echo "Missing $(VERSION_FILE)" >&2; exit 1; }
	@OLD_VERSION="$$(tr -d '[:space:]' < "$(VERSION_FILE)")"; \
	echo "$$OLD_VERSION" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$$' || { echo "Invalid semver in $(VERSION_FILE): '$$OLD_VERSION'" >&2; exit 1; }; \
	NEW_VERSION="$$(echo "$$OLD_VERSION" | awk -F. -v k="$(BUMP_KIND)" '{ \
		if (k == "major") printf "%d.0.0", $$1+1; \
		else if (k == "minor") printf "%d.%d.0", $$1, $$2+1; \
		else printf "%d.%d.%d", $$1, $$2, $$3+1; \
	}')"; \
	printf "%s\n" "$$NEW_VERSION" > "$(VERSION_FILE).tmp" && mv "$(VERSION_FILE).tmp" "$(VERSION_FILE)"; \
	echo "Bumped version: $$OLD_VERSION -> $$NEW_VERSION"; \
	git add "$(VERSION_FILE)"; \
	git commit --only "$(VERSION_FILE)" -m "Bump version: $$OLD_VERSION -> $$NEW_VERSION"

bump-major: BUMP_KIND=major
bump-major: .bump-version ## Increment major version (X.0.0) and commit VERSION

bump-minor: BUMP_KIND=minor
bump-minor: .bump-version ## Increment minor version (x.Y.0) and commit VERSION

bump-patch: BUMP_KIND=patch
bump-patch: .bump-version ## Increment patch version (x.y.Z) and commit VERSION

new-tag: .check-deps ## Create and push annotated tag (v$(VERSION) or TAG=<name>)
	@TAG_NAME="$(or $(TAG),v$(VERSION))"; \
	if [ -n "$$(git status --porcelain)" ]; then \
		echo "Error: working tree is dirty; commit or stash changes before tagging." >&2; \
		exit 1; \
	fi; \
	if git rev-parse -q --verify "refs/tags/$$TAG_NAME" >/dev/null 2>&1; then \
		echo "Error: tag $$TAG_NAME already exists." >&2; \
		exit 1; \
	fi; \
	git tag -a "$$TAG_NAME" -m "Release $$TAG_NAME" && \
	git push origin "refs/tags/$$TAG_NAME" && \
	echo "Pushed tag $$TAG_NAME"

re-tag: .check-deps ## Move existing TAG=<name> to HEAD and force-update remote
	@$(if $(TAG),,$(error re-tagging requires specifying TAG=<name>))
	@if [ -n "$$(git status --porcelain)" ]; then \
		echo "Error: working tree is dirty; commit or stash changes before re-tagging." >&2; \
		exit 1; \
	fi
	git push --delete origin "refs/tags/$(TAG)" 2>/dev/null || true
	git tag -d "$(TAG)" 2>/dev/null || true
	git tag -a "$(TAG)" -m "Release $(TAG)"
	git push origin "refs/tags/$(TAG)"

new-post: ## Scaffold bilingual draft post (SLUG=<slug>, optional SECTION=posts)
	@$(if $(SLUG),,$(error new-post requires SLUG=<slug>))
	@echo "$(SLUG)" | grep -Eq '^[a-z0-9][a-z0-9-]*$$' || { echo "Error: SLUG must match ^[a-z0-9][a-z0-9-]*$$" >&2; exit 1; }
	@echo "$(SECTION)" | grep -Eq '^[a-z0-9][a-z0-9/_-]*$$' || { echo "Error: SECTION must match ^[a-z0-9][a-z0-9/_-]*$$" >&2; exit 1; }
	@mkdir -p "content/$(SECTION)"
	@NOW="$$(date -u '+%Y-%m-%dT%H:%M:%SZ')"; \
	TITLE="$$(echo "$(SLUG)" | awk -F- '{for(i=1;i<=NF;i++){$$i=toupper(substr($$i,1,1)) substr($$i,2)} print}')"; \
	for lang in $(LANGUAGES); do \
		FILE="content/$(SECTION)/$(SLUG).$$lang.md"; \
		if [ -e "$$FILE" ]; then \
			echo "Error: $$FILE already exists." >&2; \
			exit 1; \
		fi; \
		printf "+++\ndate = '%s'\ndraft = true\ntitle = '%s'\n+++\n\n" "$$NOW" "$$TITLE" > "$$FILE"; \
		echo "Created $$FILE"; \
	done

drafts: ## List content files marked draft = true
	@grep -rnE --include='*.md' '^[[:space:]]*draft[[:space:]]*[:=][[:space:]]*true([[:space:]]|$$)' content/ || echo "No drafts found."

publish-post: ## Set draft = false on SLUG=<slug> (SECTION=posts) or FILE=<path> and run check
	@if [ -z "$(SLUG)$(FILE)" ]; then \
		echo "Error: specify SLUG=<slug> (with optional SECTION=posts) or FILE=<path>" >&2; \
		exit 1; \
	fi
	@if [ -n "$(SLUG)" ]; then \
		echo "$(SLUG)" | grep -Eq '^[a-z0-9][a-z0-9-]*$$' || { echo "Error: SLUG must match ^[a-z0-9][a-z0-9-]*$$" >&2; exit 1; }; \
		echo "$(SECTION)" | grep -Eq '^[a-z0-9][a-z0-9/_-]*$$' || { echo "Error: SECTION must match ^[a-z0-9][a-z0-9/_-]*$$" >&2; exit 1; }; \
	fi
	@FILES="$(FILE)"; \
	if [ -z "$$FILES" ]; then \
		FILES="$(foreach lang,$(LANGUAGES),content/$(SECTION)/$(SLUG).$(lang).md)"; \
	fi; \
	NOW="$$(date -u '+%Y-%m-%dT%H:%M:%SZ')"; \
	FOUND=0; \
	for f in $$FILES; do \
		if [ -f "$$f" ]; then \
			FOUND=1; \
			awk -v now="$$NOW" ' \
				/^[[:space:]]*draft[[:space:]]*=[[:space:]]*true/ { sub(/true/, "false") } \
				/^[[:space:]]*date[[:space:]]*=/ { $$0 = "date = " sprintf("%c", 39) now sprintf("%c", 39) } \
				{ print } \
			' "$$f" > "$$f.tmp" && mv "$$f.tmp" "$$f"; \
			echo "Published $$f"; \
		fi; \
	done; \
	if [ "$$FOUND" -eq 0 ]; then \
		echo "Error: no matching files found ($$FILES)" >&2; \
		exit 1; \
	fi
	$(MAKE) check
