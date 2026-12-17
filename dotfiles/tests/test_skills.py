#!/usr/bin/env python3
"""Shape check for every skill under dotfiles/agents/skills/. Stdlib only.

Run: python -m unittest discover -s dotfiles/tests -t dotfiles/tests

This exists because install-agents.py syncs that directory as one unit: it
points ~/.config/opencode/skills at this tree, so whatever ships here is the
whole skill list. Five things are checked, all of them ones a harness reads:
the file is named SKILL.md, the frontmatter parses, it carries a non-empty
name and description, folded descriptions are joined, and the name matches
the directory in kebab-case.

Deliberately not checked: file size, binary extensions, symlinks, upstream
version, and whether this README names each skill. Add a check when there is
something real to check, not before.
"""

from __future__ import annotations

import re
import unittest
from pathlib import Path

SKILLS = Path(__file__).resolve().parents[1] / "agents" / "skills"

# Frontmatter opens on line 1 and closes with a bare delimiter.
FRONTMATTER = re.compile(r"\A---\r?\n(.*?)\r?\n---\r?\n", re.DOTALL)
KEY = re.compile(r"^([A-Za-z][A-Za-z0-9_-]*):\s*(.*)$")
KEBAB = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")

MIN_SKILLS = 1


def skill_dirs() -> list[Path]:
    """Every skill directory, sorted by name."""
    if not SKILLS.is_dir():
        return []
    return sorted(p for p in SKILLS.iterdir() if p.is_dir())


def frontmatter(skill_md: Path) -> dict[str, str]:
    """Parse a SKILL.md frontmatter block. Raises ValueError when malformed."""
    match = FRONTMATTER.match(skill_md.read_text(encoding="utf-8"))
    if match is None:
        raise ValueError("no frontmatter block opening with --- on line 1")
    lines = match.group(1).splitlines()
    fields: dict[str, str] = {}
    index = 0
    while index < len(lines):
        line = lines[index]
        index += 1
        if not line.strip():
            continue
        pair = KEY.match(line)
        if pair is None:
            # Indented lines continue the previous field (nested keys such
            # as a vendored skill's author line). Fold them in.
            if line.startswith(" ") and fields:
                last = next(reversed(fields))
                fields[last] = f"{fields[last]} {line.strip()}".strip()
                continue
            raise ValueError(f"frontmatter line is not `key: value`: {line!r}")
        key, value = pair.groups()
        if key in fields:
            raise ValueError(f"duplicate frontmatter key: {key}")
        if value in {">", "|", ">-", "|-"}:
            parts: list[str] = []
            while index < len(lines) and (
                not lines[index].strip() or lines[index].startswith(" ")
            ):
                parts.append(lines[index].strip())
                index += 1
            value = " ".join(part for part in parts if part)
        fields[key] = value.strip()
    return fields


class SkillShape(unittest.TestCase):
    def test_every_skill_has_a_skill_md(self) -> None:
        missing = [p.name for p in skill_dirs() if not (p / "SKILL.md").is_file()]
        self.assertEqual(missing, [], f"skills without SKILL.md: {missing}")

    def test_frontmatter_has_a_name_and_a_description(self) -> None:
        for skill in skill_dirs():
            with self.subTest(skill=skill.name):
                fields = frontmatter(skill / "SKILL.md")
                self.assertIn("name", fields, f"{skill.name}: no name in frontmatter")
                self.assertIn(
                    "description",
                    fields,
                    f"{skill.name}: no description in frontmatter",
                )
                # The description is what a harness matches on to decide
                # whether to load a skill, so an empty one hides the skill
                # without looking like a missing key.
                self.assertTrue(
                    fields["description"].strip(),
                    f"{skill.name}: description is empty",
                )

    def test_name_matches_directory_and_is_kebab_case(self) -> None:
        for skill in skill_dirs():
            with self.subTest(skill=skill.name):
                name = frontmatter(skill / "SKILL.md")["name"]
                self.assertEqual(name, skill.name, f"{skill.name}: name must match dir")
                self.assertRegex(name, KEBAB, "name must be lowercase kebab-case")

    def test_tree_is_found(self) -> None:
        self.assertGreaterEqual(
            len(skill_dirs()), MIN_SKILLS, "no skills found; is the path right?"
        )

    def test_typesafe_skill_is_vendored(self) -> None:
        skill = SKILLS / "typesafe-ai" / "SKILL.md"
        self.assertTrue(skill.is_file(), "vendored TypeSafe skill is missing")
        description = frontmatter(skill)["description"]
        self.assertNotIn("\n", description)
        self.assertGreater(len(description), 80)


class JevSkillPolicy(unittest.TestCase):
    def test_triage_uses_the_batch_tool(self) -> None:
        text = (SKILLS / "jev-triage" / "SKILL.md").read_text(encoding="utf-8")
        self.assertIn("`jev_classify`", text)
        self.assertIn("`manual_review`", text)
        self.assertIn("truncates item text at 2,000 characters", text)

    def test_gate_uses_the_gate_tool(self) -> None:
        text = (SKILLS / "jev-gate" / "SKILL.md").read_text(encoding="utf-8")
        self.assertIn("`jev_gate`", text)
        self.assertIn("`reason_codes`", text)
        self.assertIn("`needs-changes`", text)
        self.assertIn("`abstain`", text)

    def test_route_consumes_both_checks(self) -> None:
        text = (SKILLS / "jev-route" / "SKILL.md").read_text(encoding="utf-8")
        self.assertIn("`jev_decide`", text)
        self.assertIn("`ask_user`", text)
        self.assertIn("Map every answer", text)


if __name__ == "__main__":
    unittest.main()
