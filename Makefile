.PHONY: ci format-check lint typecheck test secrets paragraph-length build-projects pages format mirror-schemas stats upgrade-deps

ci: format-check lint typecheck test secrets paragraph-length build-projects

format-check:
	uv run ruff format --check .

lint:
	uv run ruff check .

typecheck:
	uv run pyright --warnings

test:
	uv run pytest --cov --cov-fail-under=90 --junitxml=reports/junit.xml --cov-report=xml:reports/coverage.xml --cov-report=html:reports/htmlcov

secrets:
	uv run pre-commit run gitleaks --all-files

paragraph-length:
	uv run python scripts/check_paragraph_length.py

build-projects:
	uv run mood build dev-docs
	uv run mood build pages
	@for name in $$(uv run mood blueprint list --names-only); do \
		echo "uv run mood build showcase/$$name"; \
		uv run mood build showcase/$$name || exit 1; \
	done

# The GitHub Pages site under _site/: the gallery page at the root and every
# showcase under showcase/<name>/. The gallery is one page, lifted out of its
# build's edition directory so that visitors land on it rather than on the
# cover that a build puts at its root.
#
# The built-in schemas that declare an `$id` go under schemas/<sbdb_version>/,
# the address their `$id` names and that project files point at in their
# first-line comments; the directory here has to agree with those `$id`s.
# Projects in the wild keep pointing at a generation's address after this
# tool stops supporting it, so a generation's directory is never dropped
# from the site.
pages:
	rm -rf _site && mkdir _site
	uv run mood build pages --var git_commit_id=$$(git rev-parse --short HEAD)
	cp .another-mood/pages/site/default/index.html _site/index.html
	@for name in $$(uv run mood blueprint list --names-only); do \
		echo "uv run mood build showcase/$$name --site-dir _site/showcase/$$name"; \
		uv run mood build showcase/$$name --site-dir _site/showcase/$$name || exit 1; \
	done
	mkdir -p _site/schemas/1
	cp $$(grep -l '^\$$id:' src/another_mood/resources/schemas/*.yaml) _site/schemas/1/

upgrade-deps:
	scripts/upgrade_deps.sh

format:
	uv run ruff format .

mirror-schemas:
	cp src/another_mood/resources/schemas/*.yaml docs/reference/schemas/

# Project-size overview. cloc (the de-facto line counter) is run via the
# bundled `cloc-python`, fetched and cached by `uvx` — no system install.
# `--vcs=git` with a path counts only git-tracked files under that area.
STAT_AREAS = src tests

stats:
	@uvx cloc-python --vcs=git .
	@for d in $(STAT_AREAS); do \
		echo ""; \
		echo "== $$d =="; \
		uvx cloc-python --vcs=git "$$d"; \
	done
