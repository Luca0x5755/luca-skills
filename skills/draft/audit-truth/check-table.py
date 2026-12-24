"""檢查一份比對表：一張表、每列四欄、結果合法、有引文，且引文真的存在於 repo。

用法：
    python check-table.py <table.md> --repo <repo 根目錄> [--sort]

合格 exit 0，有問題 exit 1 並逐行列出，參數或檔案錯誤 exit 2。
兩種情況都會印出每份文件各結果的筆數。--sort 依對照來源重排並改寫該檔。
"""

import argparse
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

RESULTS = ("Divergent", "Equal", "Holds", "Unchecked", "already filed")
MAX_FILE = 2_000_000
SKIP_DIRS = {".git", "node_modules", "dist", "build", "coverage"}


def squash(text):
    """去掉空白、Markdown 記號與反引號的替身，讓跨行、粗體、內含反引號的引文對得上。"""
    return re.sub(r"\\n|[\s`ˋ'*\\⏎]", "", text)


def repo_files(root):
    listed = subprocess.run(["git", "-C", str(root), "ls-files", "-z"], capture_output=True)
    if listed.returncode == 0 and listed.stdout:
        return [root / p for p in listed.stdout.decode("utf-8").split("\0") if p]
    return [p for p in root.rglob("*") if not SKIP_DIRS.intersection(p.relative_to(root).parts)]


def corpus(root):
    parts = []
    for path in repo_files(root):
        if not path.is_file() or path.stat().st_size > MAX_FILE:
            continue
        data = path.read_bytes()
        if b"\0" not in data:
            parts.append(squash(data.decode("utf-8", "ignore")))
    return "\n".join(parts)


def cells(line):
    return [c.strip() for c in re.split(r"(?<!\\)\|", line.strip())[1:-1]]


def result_of(cell):
    plain = cell.replace("*", "").strip()
    return next((r for r in RESULTS if plain.startswith(r)), None)


def quotes(cell):
    return [a or b for _, a, b in re.findall(r"(`+)(.+?)(?<!`)\1(?!`)|「([^」]+)」", cell)]


def is_rule(line):
    return re.fullmatch(r"\|(\s*:?-+:?\s*\|)+", line.strip()) is not None


def row_problems(row, text):
    if len(row) != 4:
        return [f"{len(row)} cells, expected 4"]
    result = result_of(row[3])
    if result is None:
        return [f"result not one of {', '.join(RESULTS)}: {row[3][:40]}"]
    if result == "Unchecked" or "ABSENT" in row[2]:
        return []
    found = quotes(row[2])
    if not found:
        return ["no quote in the counterpart cell"]
    pieces = [p for q in found for p in re.split(r"…|\.\.\.", q)]
    return [f"quote not in the repo: {p.strip()[:80]}" for p in pieces if squash(p) not in text]


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser()
    parser.add_argument("table", type=Path)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--sort", action="store_true")
    args = parser.parse_args()
    if not args.table.is_file() or not args.repo.is_dir():
        parser.error("table or repo not found")

    lines = args.table.read_text(encoding="utf-8").splitlines()
    rules = [i for i, line in enumerate(lines) if is_rule(line)]
    headers = {i - 1 for i in rules}
    at = [i for i, line in enumerate(lines) if line.startswith("|") and i not in headers and i not in rules]
    text = corpus(args.repo)

    problems = [] if at else ["no rows"]
    problems += [f"line {i}: second table" for i in rules[1:]]
    counts = Counter()
    for i in at:
        row = cells(lines[i])
        problems += [f"line {i + 1}: {p}" for p in row_problems(row, text)]
        if len(row) == 4:
            counts[(row[0].split("#")[0], result_of(row[3]) or "?")] += 1

    if args.sort and at and len(rules) == 1:
        # 欄數不對的列排在最後，等人修
        ordered = sorted((lines[i] for i in at), key=lambda s: (len(cells(s)) != 4, cells(s)[2:3]))
        for i, line in zip(at, ordered):
            lines[i] = line
        args.table.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")

    for (doc, result), n in sorted(counts.items()):
        print(doc, result, n)
    for p in problems:
        print("✗", p)
    print(f"{len(at)} rows, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
