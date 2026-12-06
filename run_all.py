"""Run every notebook in analysis/ in order (00, 01, ... 09), saving outputs in place.

Usage:
    python run_all.py            # all notebooks
    python run_all.py 06         # start from 06_baselines (skip data download / cleaning / EDA)
"""
import subprocess
import sys
from pathlib import Path

ANALYSIS = Path(__file__).resolve().parent / "analysis"

# optional first argument: notebook number to start from
start = sys.argv[1] if len(sys.argv) > 1 else "00"

notebooks = sorted(p for p in ANALYSIS.glob("*.ipynb") if p.name[:2] >= start)

for nb in notebooks:
    print(f"running {nb.name} ...", flush=True)
    subprocess.run(
        [
            sys.executable, "-m", "jupyter", "nbconvert",
            "--to", "notebook", "--execute", "--inplace",
            "--ExecutePreprocessor.timeout=3600",
            nb.name,
        ],
        cwd=ANALYSIS,
        check=True,
    )

print("done")
