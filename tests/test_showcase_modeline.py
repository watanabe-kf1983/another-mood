"""Check that every showcase content YAML names the schema it is written against.

Each YAML file under ``showcase/*/contents/`` opens with a
yaml-language-server modeline pointing at its project's
``definition/schema.yaml``.  Nothing reads that comment at build time, so
this test is what keeps it from being forgotten on a new file or left
pointing at the wrong place when a file moves into a subdirectory.
"""

import re
from collections.abc import Iterator
from pathlib import Path

import pytest

_REPO_ROOT = Path(__file__).resolve().parent.parent
_SHOWCASE_DIR = _REPO_ROOT / "showcase"

_MODELINE = re.compile(r"# yaml-language-server: \$schema=(?P<path>\S+)")
_YAML_SUFFIXES = frozenset({".yaml", ".yml"})


def test_content_yaml_opens_with_schema_modeline() -> None:
    content_files = tuple(_content_yaml_files())
    assert content_files, f"no content YAML files found under {_SHOWCASE_DIR}"

    offenders = sorted(
        str(content_file.relative_to(_REPO_ROOT))
        for content_file, schema_file in content_files
        if _modeline_target(content_file) != schema_file
    )
    if offenders:
        pytest.fail(
            "first line must be a `# yaml-language-server: $schema=<path>` "
            "comment whose relative path resolves to the project's "
            f"definition/schema.yaml: {offenders}"
        )


def _content_yaml_files() -> Iterator[tuple[Path, Path]]:
    """Yield each content YAML file with the schema file it must point at."""
    return (
        (content_file, project_dir / "definition" / "schema.yaml")
        for project_dir in sorted(_SHOWCASE_DIR.iterdir())
        if (project_dir / "contents").is_dir()
        for content_file in sorted((project_dir / "contents").rglob("*"))
        if content_file.suffix.lower() in _YAML_SUFFIXES
    )


def _modeline_target(content_file: Path) -> Path | None:
    with content_file.open(encoding="utf-8") as lines:
        match = _MODELINE.fullmatch(lines.readline().rstrip("\n"))
    if match:
        return (content_file.parent / match["path"]).resolve()
    else:
        return None
