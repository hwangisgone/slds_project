# SLDS LS02: predicting major flight disruptions

TODO
To be completed (see Part 10 of the to-do list).

## Reproduce
1. Python 3.11 or newer.
2. `pip install -r requirements.txt`
3. `python run_all.py`: runs every notebook in `analysis/` in order. `00_get_data.ipynb` downloads the raw data (not included) into `data_raw/`; the others write tables to `data_processed/` and plots to `figures/`.

## Layout
- `analysis/00_get_data.ipynb`: retrieval (the rubric's `get_data.R`)
- `analysis/01_load.ipynb` ... `09_diagnosis.ipynb`: the ordered analysis
- `analysis/config.py`, `analysis/helpers.py`: settings and shared functions (the rubric's `R/` folder)
