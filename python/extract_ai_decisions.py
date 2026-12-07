"""extract_ai_decisions.py
Pull the AI's decisions and its stated reasoning out of a SPELL model folder, per group,
for the SPELL-B decision trail. Reads only; writes one JSON file.

Usage: python3 -I python/extract_ai_decisions.py <SPELL model folder> <output json>

What it extracts:
  sorting  - every taxon the AI placed (or set aside, or sent one rank deeper with RESOLVE),
             with the rank, the answer and the AI's stated reasoning (03_group_species.log)
  diet     - each group's diet summary (04d_diet_summaries.json) and final diet column
             (05_diet_matrix.csv)
  params   - P/B, Q/B, trophic level and the AI's stated rationale (07_raw_ewe.xlsx)
Labels: everything here is "the model's stated reasoning", not proof of why it chose.
"""
import csv, json, re, sys, os

model_dir, out_path = sys.argv[1], sys.argv[2]
TS = re.compile(r"^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d,\d+ - (\w+) - (.*)$")

def read_log(path):
    """Split the log into entries; continuation lines are joined to their entry."""
    entries = []
    for line in open(path, encoding="utf-8", errors="replace"):
        m = TS.match(line.rstrip("\n"))
        if m:
            entries.append([m.group(2)])
        elif entries:
            entries[-1].append(line.rstrip("\n"))
    return ["\n".join(e) for e in entries]

def last_json(text):
    blocks = re.findall(r"\{[^{}]*\}", text, re.S)
    for b in reversed(blocks):
        try:
            return json.loads(b)
        except Exception:
            continue
    return None

# --- sorting ---------------------------------------------------------------
entries = read_log(os.path.join(model_dir, "03_group_species.log"))
sorting, chunk, depth = [], None, None
for e in entries:
    if e.startswith("Processing ") and " taxa at level " in e:
        depth = int(re.search(r"level (\d+)", e).group(1))
    if e.startswith("Starting to process chunk with taxa:"):
        chunk = re.findall(r"'([^']+)'", e)
    elif e.startswith("Claude response:") and chunk:
        text = e[len("Claude response:"):].strip()
        ans = last_json(text)
        if not ans or not set(ans) & set(chunk):
            continue                      # a different kind of call (e.g. taxonomy lookup)
        reasoning = text[: text.rfind("{")].strip() if "{" in text else ""
        for taxon, group in ans.items():
            if taxon in chunk:
                sorting.append({"taxon": taxon, "rank_level": depth, "answer": group,
                                "stated_reasoning": reasoning[:3000]})
        chunk = None

RANKS = ["Kingdom", "Phylum", "Class", "Order", "Family", "Genus", "Species"]
for s in sorting:
    s["rank"] = RANKS[s["rank_level"]] if s["rank_level"] is not None and s["rank_level"] < len(RANKS) else None

# --- diets -------------------------------------------------------------------
summ = json.load(open(os.path.join(model_dir, "04d_diet_summaries.json")))
rows = list(csv.reader(open(os.path.join(model_dir, "05_diet_matrix.csv"))))
preds, prey = rows[0][1:], [r[0] for r in rows[1:]]
diet = {}
for j, p in enumerate(preds):
    col = {prey[i]: float(rows[i + 1][j + 1]) for i in range(len(prey)) if float(rows[i + 1][j + 1]) > 0}
    s = summ.get(p) or summ.get(p.split(" (")[0]) or {}
    text = s.get("diet_proportions", {}).get("Summary") if isinstance(s, dict) and isinstance(s.get("diet_proportions"), dict) else s
    diet[p] = {"diet": dict(sorted(col.items(), key=lambda kv: -kv[1])),
               "summary": (text if isinstance(text, str) else json.dumps(text))[:4000],
               "eaten_by": [preds[k] for k in range(len(preds)) if p in prey and float(rows[prey.index(p) + 1][k + 1]) > 0]}

# --- parameters --------------------------------------------------------------
import openpyxl
ws = openpyxl.load_workbook(os.path.join(model_dir, "07_raw_ewe.xlsx"), read_only=True).worksheets[0]
params = {}
for r in list(ws.iter_rows(values_only=True))[1:]:
    params[r[1]] = {"pb_per_year": r[2], "qb_per_year": r[3], "trophic_level": r[4], "stated_rationale": r[5]}

json.dump({"model_dir": model_dir, "sorting": sorting, "diet": diet, "params": params},
          open(out_path, "w"), indent=1)
answers = {}
for s in sorting: answers[s["answer"]] = answers.get(s["answer"], 0) + 1
print(len(sorting), "sorting answers;", sum(1 for s in sorting if s["answer"] == "RESOLVE"), "RESOLVE;",
      len(diet), "diets;", len(params), "parameter rows")
