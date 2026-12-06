# AI use log

## Tool

| Tool | Provider | How we used it |
|---|---|---|
| Claude, Claude Code | Anthropic | Chat and edits inside the project folder |
| ChatGPT | OpenAI | Chat questions, explanations and comparing options |

## Summary

- **Report:** AI helped write and edit the report text: shorter wording, plainer English, structure and layout. We decided what the report says, and every number in it comes from our notebook output.
- **Figures:** AI wrote first versions of the plotting code for the figures. We reviewed the code.
- **Analysis code:** The team coded data loading, cleaning, features, models, diagnostics and evaluation were coded by the team. AI reviewed this code and suggested fixes, which we checked and applied ourselves.
- **Questions and guidance:** we asked AI to explain methods and terms, compare options (for example models, metrics and data sources) and look up background information. We treated the answers as starting points and checked them against course material,documentation and the original sources before using them.
- **Not done by AI:** choosing the question, the data sources, the target, the split design, the methods and the conclusions. AI did not produce observations, results or citations.

## Examples

| Purpose | Representative prompt | What AI produced | How we checked it |
|---|---|---|---|
| Plotting code for EDA figures | "plot daily disruption rate as a line graph using all the data from 2023-2024" | First version of matplotlib code | Rewrote the code, re-ran the notebook, see if the graphs make sense and look nice |
| Shorten the abstract | "check abstract if anything can be removed so abstract is shorter and to the point" | Shorter abstract | Checked numbers, results and overall correctness of the content generated |
| Data dictionary layout | "data dictionary, should sort field by field at source, used by both algo, then specific use" | Regrouped table and wording | Checked field names and source definitions, field usage against the BTS, NOAA documentation and our code |
| Plain wording | "rewrite better, simpler more concise" | Edited sentences | Read through all of it, making sure emeaning and numbers unchanged |
| Alignment check | "check if the notes and data produced from EDA matches with what in report" | A summary of what differs | Check the mismatch and fixes them |
| Questions about methods | "what is the difference between lasso and ridge logistic regression, and when is each preferred?" | Explanation | Checked against course notes and online documentation |
| Background information | "where can I find hourly weather data for U.S. airports?" | Pointers to sources | Opened and checked the sources ourselves, check if they can be used, cited the original sources |

## Data

The public data were used (BTS flight records, public domain, and NOAA GHCNh weather, CC0) were not uploaded to any AI service.