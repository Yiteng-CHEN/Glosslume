"""Read what a model returned, forgiving about fences, thinking tags and stray text."""
from __future__ import annotations

import json
import re

KINDS = ("term", "academic", "common")


class ParseError(Exception):
    pass


# A string value that lost its closing quote runs into the next key:  "why": "...，"other_senses": [..]
# In valid JSON the comma before a key always follows a quote, bracket, digit or literal, never ordinary text.
_LOST_QUOTE = re.compile(r'''(?<![\s"\]\}0-9])(?<!true)(?<!false)(?<!null)\s*[,，]\s*"(span|lemma|pos|sense|why|other_senses|kind)"\s*:''')


def _clean(text: str) -> str:
    text = re.sub(r"<think>.*?</think>", "", text, flags=re.S | re.I)
    text = re.sub(r"^.*?</think>", "", text, flags=re.S | re.I)      # thinking tag opened elsewhere
    return text.strip()


def _first_object(text: str) -> str:
    start = text.find("{")
    if start < 0:
        raise ParseError("no JSON object")
    depth, in_str, esc = 0, False, False
    for i in range(start, len(text)):
        ch = text[i]
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
        elif ch == '"':
            in_str = True
        elif ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
    raise ParseError("unterminated JSON object")


def parse_word(text: str, clicked: str) -> dict:
    body = _clean(text).replace("```json", "").replace("```", "")
    try:
        raw = _first_object(body)
    except ParseError:
        raw = _first_object(_LOST_QUOTE.sub(r'", "\1":', body))
    try:
        d = json.loads(raw)
    except ValueError as e:
        try:
            d = json.loads(_LOST_QUOTE.sub(r'", "\1":', raw))
        except ValueError:
            raise ParseError(str(e))
    if not isinstance(d, dict) or not str(d.get("sense", "")).strip():
        raise ParseError("no sense")
    others = d.get("other_senses") or []
    if isinstance(others, str):
        others = [others]
    kind = str(d.get("kind", "common")).lower()
    return {
        "span": str(d.get("span") or clicked).strip() or clicked,
        "lemma": str(d.get("lemma") or d.get("span") or clicked).strip(),
        "pos": str(d.get("pos", "")).strip(),
        "sense": str(d["sense"]).strip(),
        "why": str(d.get("why", "")).strip(),
        "other_senses": [str(x).strip() for x in others if str(x).strip()][:3],
        "kind": kind if kind in KINDS else "common",
    }


def plain_answer(text: str) -> str:
    """A reply that is ordinary prose (no JSON at all) is still readable; anything that looks like broken JSON is not."""
    text = _clean(text)
    return "" if "{" in text or "```" in text else text[:200]


def looks_broken(sense: str) -> bool:
    """A raw model reply that an earlier version stored as if it were a meaning."""
    return sense.lstrip().startswith(("{", "```"))


SECTIONS = ("Translation", "Core", "Structure", "Hard words")


def split_sections(text: str) -> dict[str, str]:
    out: dict[str, str] = {}
    cur = None
    for line in _clean(text).splitlines():
        m = re.match(r"^\s*#{1,3}\s*(Translation|Core|Structure|Hard words)\s*$", line, re.I)
        if m:
            cur = next(s for s in SECTIONS if s.lower() == m.group(1).lower())
            out[cur] = ""
        elif cur:
            out[cur] += line + "\n"
    return {k: v.strip() for k, v in out.items()}
