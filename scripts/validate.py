#!/usr/bin/env python3
"""Validate skill structure, references, adapters, and eval fixtures."""

from __future__ import annotations

import json
import re
import sys
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SKILL_DIR = ROOT / "agent-skills-system"
SKILL = SKILL_DIR / "SKILL.md"
MODES = (
    "karpathy_mode",
    "rauch_mode",
    "levels_mode",
    "swyx_mode",
    "theo_mode",
    "amjad_mode",
)
GUIDANCE = {
    "engineering-loops",
    "verification",
    "context-state",
    "security-autonomy",
    "tool-design",
    "long-horizon",
}
LOVABLE_ARCHIVE = ROOT / "dist/skillmaxxing-lovable.zip"


def fail(errors: list[str], message: str) -> None:
    errors.append(message)


def frontmatter(text: str) -> dict[str, str]:
    match = re.match(r"^---\n(.*?)\n---\n", text, re.DOTALL)
    if not match:
        return {}
    result: dict[str, str] = {}
    for line in match.group(1).splitlines():
        if ":" in line:
            key, value = line.split(":", 1)
            result[key.strip()] = value.strip()
    return result


def validate() -> list[str]:
    errors: list[str] = []
    text = SKILL.read_text(encoding="utf-8")
    metadata = frontmatter(text)

    if set(metadata) != {"name", "description"}:
        fail(errors, "SKILL.md frontmatter must contain only name and description")
    if metadata.get("name") != "agent-skills-system":
        fail(errors, "SKILL.md name must be agent-skills-system")
    if len(metadata.get("description", "")) < 80:
        fail(errors, "SKILL.md description must include clear trigger boundaries")
    if text.count("\n") + 1 > 500:
        fail(errors, "SKILL.md must remain under 500 lines")

    references = re.findall(r"\[[^]]+\]\((references/[^)]+\.md)\)", text)
    for relative in references:
        if not (SKILL_DIR / relative).is_file():
            fail(errors, f"missing referenced file: {relative}")
    if len(set(references)) < 7:
        fail(errors, "SKILL.md must link all mode and operational references directly")

    modes_text = (SKILL_DIR / "references/modes.md").read_text(encoding="utf-8")
    required_fields = ("Optimizes:", "Sacrifices:", "First move:", "Required artifact:", "Switch signal:", "Hard no:")
    for mode in MODES:
        marker = f"## `{mode}`"
        if modes_text.count(marker) != 1:
            fail(errors, f"mode must occur exactly once: {mode}")
            continue
        section = modes_text.split(marker, 1)[1].split("\n## ", 1)[0]
        for field in required_fields:
            if field not in section:
                fail(errors, f"{mode} is missing {field}")

    eval_path = ROOT / "evals/routing.json"
    try:
        cases = json.loads(eval_path.read_text(encoding="utf-8"))["cases"]
    except (OSError, KeyError, json.JSONDecodeError) as exc:
        fail(errors, f"invalid eval fixture: {exc}")
        cases = []
    ids: set[str] = set()
    for case in cases:
        case_id = case.get("id", "<missing>")
        if case_id in ids:
            fail(errors, f"duplicate eval id: {case_id}")
        ids.add(case_id)
        if not case.get("prompt"):
            fail(errors, f"eval case lacks prompt: {case_id}")
        if "failure_mode" in case and not isinstance(case["failure_mode"], bool):
            fail(errors, f"failure_mode must be boolean in {case_id}")
        if case.get("should_trigger", True):
            if case.get("expected_mode") not in MODES:
                fail(errors, f"invalid expected mode in {case_id}")
            unknown = set(case.get("required_guidance", [])) - GUIDANCE
            if unknown:
                fail(errors, f"unknown guidance in {case_id}: {sorted(unknown)}")
    represented = {case.get("expected_mode") for case in cases}
    missing_modes = set(MODES) - represented
    if missing_modes:
        fail(errors, f"eval suite does not cover modes: {sorted(missing_modes)}")

    negative_cases = [case for case in cases if case.get("should_trigger") is False]
    negative_ratio = len(negative_cases) / len(cases) if cases else 0
    if negative_ratio < 0.20:
        fail(errors, f"eval suite needs more negative trigger cases: {len(negative_cases)}/{len(cases)} ({negative_ratio:.0%}, target 20-30%)")

    failure_cases = [case for case in cases if case.get("failure_mode") is True]
    if len(failure_cases) < 3:
        fail(errors, f"eval suite needs failure mode cases: {len(failure_cases)} found, target 3+")

    try:
        output_schema = json.loads((ROOT / "evals/structured-output-schema.json").read_text(encoding="utf-8"))
        properties = output_schema["properties"]
        required = set(output_schema["required"])
        schema_modes = set(properties["selected_mode"].get("enum", []))
        schema_guidance = set(properties["loaded_guidance"]["items"].get("enum", []))
    except (OSError, KeyError, TypeError, json.JSONDecodeError) as exc:
        fail(errors, f"invalid structured output schema: {exc}")
    else:
        expected_required = {"triggered", "bottleneck", "selected_mode", "first_move", "acceptance_criteria"}
        if required != expected_required:
            fail(errors, "structured output schema required fields do not match the routing contract")
        if schema_modes != set(MODES) | {"none"}:
            fail(errors, "structured output schema modes do not match the routing contract")
        if schema_guidance != GUIDANCE:
            fail(errors, "structured output schema guidance does not match the routing contract")

    loader = (ROOT / ".agents/skills/agent-skills-system/SKILL.md").read_text(encoding="utf-8")
    if "../../../agent-skills-system/SKILL.md" not in loader:
        fail(errors, "repo skill loader must point to the canonical skill")
    if frontmatter(loader).get("description") != metadata.get("description"):
        fail(errors, "repo skill loader description must match the canonical skill")

    root_loader = (ROOT / "SKILL.md").read_text(encoding="utf-8")
    if frontmatter(root_loader).get("description") != metadata.get("description"):
        fail(errors, "root loader description must match the canonical skill")

    openai_yaml = (SKILL_DIR / "agents/openai.yaml").read_text(encoding="utf-8")
    if "$agent-skills-system" not in openai_yaml:
        fail(errors, "openai.yaml default_prompt must explicitly name $agent-skills-system")

    version = (SKILL_DIR / "VERSION").read_text(encoding="utf-8").strip()
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        fail(errors, "VERSION must use semantic version syntax")
    elif f"## [{version}]" not in (ROOT / "CHANGELOG.md").read_text(encoding="utf-8"):
        fail(errors, "VERSION must have a matching changelog release")

    expected_archive = {
        path.relative_to(ROOT).as_posix(): path
        for path in SKILL_DIR.rglob("*")
        if path.is_file()
    }
    try:
        with zipfile.ZipFile(LOVABLE_ARCHIVE) as archive:
            members = {member.filename: member for member in archive.infolist() if not member.is_dir()}
            if set(members) != set(expected_archive):
                fail(errors, "Lovable archive contents do not match the canonical skill")
            for name, path in expected_archive.items():
                member = members.get(name)
                if member is None:
                    continue
                if member.file_size > 1_000_000:
                    fail(errors, f"Lovable archive file exceeds 1 MB: {name}")
                if archive.read(name) != path.read_bytes():
                    fail(errors, f"Lovable archive file is stale: {name}")
            if sum(member.file_size for member in members.values()) > 10_000_000:
                fail(errors, "Lovable archive expands beyond 10 MB")
        if LOVABLE_ARCHIVE.stat().st_size > 50_000_000:
            fail(errors, "Lovable archive exceeds 50 MB")
    except (OSError, zipfile.BadZipFile) as exc:
        fail(errors, f"invalid Lovable archive: {exc}")

    adapters = {
        "AGENTS.md": "agent-skills-system/SKILL.md",
        "CLAUDE.md": "agent-skills-system/SKILL.md",
        "GEMINI.md": "agent-skills-system/SKILL.md",
        "CONVENTIONS.md": "agent-skills-system/SKILL.md",
        ".continue/rules/agent-skills-system.md": "agent-skills-system/SKILL.md",
        "templates/cursor/agent-skills-system.mdc": "agent-skills-system/SKILL.md",
        "templates/windsurf/agent-skills-system.md": "agent-skills-system/SKILL.md",
    }
    for relative, required in adapters.items():
        adapter_text = (ROOT / relative).read_text(encoding="utf-8")
        if required not in adapter_text:
            fail(errors, f"adapter does not reference canonical skill: {relative}")

    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    for target in re.findall(r"\[[^]]+\]\(([^)]+)\)", readme):
        if "://" in target or target.startswith("#"):
            continue
        local_target = target.split("#", 1)[0]
        if local_target and not (ROOT / local_target).exists():
            fail(errors, f"README local link is missing: {local_target}")

    return errors


def main() -> int:
    errors = validate()
    if errors:
        for error in errors:
            print(f"ERROR: {error}", file=sys.stderr)
        return 1
    print("skillmaxxing validation passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
