// =====================================================================
// SLDS 42.510 final report — flight disruption at booking time
// Every number comes from results/*.csv or notebook output.
// Do not replace a TODO with an unverified value.
//
// Compile: tinymist compile --root . report/main.typ report/report_draft.pdf
// Figures: show-figures reads PNGs from fig-dir.
// =====================================================================

// ---------- settings ----------
#let show-figures = true
#let fig-dir = "../figures/"

// ---------- helpers ----------
#import "template.typ": report, need-review

#let todo(body, long: false) = need-review(color: red, inline: not long)[
  #text(fill: red.darken(30%), size: 0.9em)[*TODO:* #body]
]

#let nbfig(file, caption, height: 4.8cm, width: 100%) = figure(
  if show-figures {
    box(width: width, height: height, image(fig-dir + file, width: 100%, height: 100%, fit: "contain"))
  } else {
    rect(
      width: width,
      height: height,
      fill: luma(240),
      stroke: (paint: luma(150), dash: "dashed"),
      align(center + horizon, text(size: 8pt, fill: luma(90))[
        Figure placeholder \ #raw(file)
      ]),
    )
  },
  kind: image,
  caption: caption,
)

// ---------- document ----------
#set document(title: "Which flights will be badly disrupted? Predicting major delays and cancellations at booking time")

#let appendix-content = [
= Data dictionary <app:dict>

#let dict-group(body) = table.cell(colspan: 3, fill: luma(238), inset: (x: 5pt, y: 4pt))[#text(weight: "bold")[#body]]

#let src(body) = text(style: "italic")[#body]

Definitions in _italics_ are quoted from the BTS documentation (included in the data prezipped) and the NOAA GHCNh documentation. The plain text under them adds context for this study.

All BTS times are local times at the airport.

"Both models" means the lasso logistic regression and the random forest.

#[
#set par(justify: false, leading: 0.5em)
#show table: set text(size: 8.6pt)
#show figure: set block(breakable: true)
#figure(
  table(
    columns: (3.4cm, 1fr, 3.3cm),
    align: (left + top, left + top, left + top),
    inset: (x: 5pt, y: 3.4pt),
    table.header([Variable], [Meaning], [Use]),

    dict-group[Flight records from BTS (source fields)],
    [`Year`], [#src[Year.] \ Sets the split: 2023 train, 2024 validation, 2025 test.], [Split, EDA],
    [`Month`], [#src[Month.] \ 1--12, treated as a category.], [Both models, baseline D, EDA],
    [`DayOfWeek`], [#src[Day of Week.] \ 1 = Monday to 7 = Sunday, treated as a category.], [Both models, EDA],
    [`FlightDate`], [#src[Flight Date (yyyymmdd).] \ The scheduled date. Orders flights in time for the track records, flags holidays and groups flights by day.], [Track records, holiday flag, diagnostics],
    [`Reporting_Airline`], [#src[Unique Carrier Code.] \ Two-character code of the airline that operated and reported the flight, for example DL or F9.], [EDA, and builds `airline_grp` and `rate_airline_origin`],
    [`Flight_Number_` `Reporting_Airline`], [#src[Flight Number.] \ Meaningful only together with the airline. Numbers are reassigned between years.], [Coverage check only],
    [`Origin`], [#src[Origin Airport.] \ Three-letter code of the departure airport, one of ATL, DEN, JFK, MIA, ORD, SFO.], [Both models, baseline D, EDA],
    [`Dest`], [#src[Destination Airport.] \ Three-letter code of the arrival airport, one of the same six.], [Both models, EDA],
    [`CRSDepTime`], [#src[CRS Departure Time (local time: hhmm).] \ CRS is the airline's reservation system, so this is the timetable departure time a traveller sees when booking.], [Gives `dep_hour`],
    [`CRSArrTime`], [#src[CRS Arrival Time (local time: hhmm).] \ The timetable arrival time at the destination.], [Gives `arr_hour`],
    [`CRSElapsedTime`], [#src[CRS Elapsed Time of Flight, in Minutes.] \ The scheduled flight time. Almost the same information as distance (correlation 0.98), so dropped.], [EDA only],
    [`Distance`], [#src[Distance between airports (miles).] \ Fixed by the route, and the disruption rate barely changes with it, so dropped.], [EDA only],
    [`DepDelay`], [#src[Difference in minutes between scheduled and actual departure time. Early departures show negative numbers.] \ Empty for cancelled flights.], [Target, EDA, sensitivity checks],
    [`Cancelled`], [#src[Cancelled Flight Indicator (1=Yes).]], [Target, EDA, sensitivity checks],
    [`CancellationCode`], [#src[Specifies The Reason For Cancellation.] \ A = carrier, B = weather, C = National Aviation System (air traffic control), D = security.], [EDA only],
    [`Diverted`], [#src[Diverted Flight Indicator (1=Yes).] \ The flight landed at another airport. The target uses the departure delay, which is recorded for these flights too.], [Quality check only],

    dict-group[Hourly weather from NOAA GHCNh, 2023--2024 (source fields)],
    [`STATION`], [#src[Station identifier.] \ The weather station at each of the six airports (one station per airport).], [Matches weather to airport],
    [`Year`, `Month`, `Day`, `Hour`, `Minute`], [#src[Date and time of the observation (UTC).] \ Converted to the airport's local time, so the hour matches the flight timetable.], [Gives month and local hour],
    [`temperature`], [#src[Air temperature (°C).] \ Measured about 2 m above the ground.], [Averaged into `temp` and `snowy`],
    [`precipitation`], [#src[Total liquid precipitation, rain or melted snow (mm).] \ Amount since the previous report.], [Averaged into `precip` and `snowy`],
    [`wind_speed`], [#src[Wind speed (m/s).]], [Averaged into `wind`],
    [`visibility`], [#src[Horizontal visibility (km).] \ How far an object can be seen and identified.], [Averaged into `vis`],

    dict-group[Built from the source and used by both models],
    [`airline_grp`], [`Reporting_Airline`, with the four smallest carriers between these airports (9E, YX, MQ, OH, each under 2,000 flights) merged into "Other", so no category has only a few flights.], [Both models, diagnostics],
    [`near_hol`], [1 if the flight is within two days before or after a U.S. federal holiday, 0 otherwise.], [Both models],
    [`rate_route`], [Track record of the route: the share of flights on the same route on earlier days that were disrupted, pulled towards the overall rate when there are few such flights ($m = 50$). For 2025 the history stops at the end of 2024.], [Both models, baseline B1],
    [`rate_airline_origin`], [Track record of the airline at the departure airport, built the same way.], [Both models],
    [`rate_origin_hour`], [Track record of the departure airport at the same scheduled hour, built the same way.], [Both models],
    table.cell(colspan: 3, inset: (x: 5pt, y: 3pt))[#text(style: "italic")[Typical weather: 2023--2024 averages for each airport, month and local hour. Each one enters twice, at the origin for the departure hour and at the destination for the arrival hour. It describes the usual climate, not the forecast for the day.]],
    [`precip`], [Typical precipitation (mm) at that airport, month and hour.], [Both models],
    [`wind`], [Typical wind speed (m/s) at that airport, month and hour.], [Both models],
    [`temp`], [Typical temperature (°C) at that airport, month and hour.], [Both models],
    [`vis`], [Typical visibility (km) at that airport, month and hour.], [Both models],
    [`snowy`], [Typical share of hours with some precipitation while the temperature is at or below 0 °C (snow conditions) at that airport, month and hour.], [Both models],

    dict-group[Built from the source for one model, a baseline, the EDA or the evaluation],
    [`dep_hour`], [Scheduled departure hour, 0--23, from `CRSDepTime`.], [Random forest, baselines A and D, EDA],
    [`dep_bin`], [`dep_hour` grouped into five blocks: early 5--8, midday 9--14, afternoon 15--18, evening 19--20 and late night 21--4. Lets the logistic model follow the curved pattern of risk across the day.], [Lasso only],
    [`arr_hour`], [Scheduled arrival hour, 0--23, from `CRSArrTime`. Only used to look up the destination weather.], [Weather lookup only],
    [`route`], [Origin and destination joined, for example ATL--JFK. There are 30 routes.], [EDA, grouping for track records],
    [`rate_route_hour`], [Track record of the route at the same scheduled hour, built like the other track records.], [Baseline B2 only],
    [`rate_flightno`], [Track record of the same airline and flight number, built like the other track records. Used only to count how many 2025 flights have no history under their flight number.], [Coverage check only],
    [`disrupt`], [1 if the flight was cancelled or left 60 or more minutes late (`Cancelled` = 1 or `DepDelay` $>= 60$), 0 otherwise.], [Target],
    [`split`], [Train/validation/test, taken from `Year`.], [],
  ),
  caption: [Variables used in analysis and modeling.],
)
]

#pagebreak()
= Additional figures

#let afig = 4.8cm
#grid(
  columns: (1fr, 1fr),
  gutter: 0.8em,
  [#nbfig("eda_b4_rate_by_Month.png", [Disruption rate by month, 2023--2024.], height: afig) <fig:month>],
  [#nbfig("eda_b3_rate_by_Reporting_Airline.png", [Disruption rate by reporting airline, 2023--2024.], height: afig) <fig:airline>],
  [#nbfig("eda_b7b_airline_origin_heatmap.png", [Disruption rate by airline and origin airport, 2023--2024.], height: afig) <fig:airline-origin>],
  [#nbfig("eda_b6_route_funnel.png", [Disruption rate of each route by its number of flights, 2023--2024.], height: afig) <fig:route>],
  [#nbfig("eda_c2_daily_rate.png", [Daily disruption rate with 7-day average, 2023--2024.], height: afig) <fig:daily>],
  [#nbfig("eda_c3_cancel_reasons.png", [Reasons given for cancellations, 2023--2024.], height: afig) <fig:cancel>],
  [#nbfig("threshold_cost_curves.png", [Cost per flight by cut-off on 2024, with a miss costing 5 false alarms.], height: afig) <fig:cost>],
  [#nbfig("diag_calibration.png", [Predicted versus observed disruption rate by risk decile, 2025.], height: afig) <fig:calib>],
  [#nbfig("model_lasso_coefs.png", [The 20 largest lasso coefficients, model fit on 2023.], height: afig) <fig:coefs>],
  [#nbfig("model_rf_importance.png", [Random forest: drop in 2024 AUC when each predictor is shuffled.], height: afig) <fig:importance>],
)
#nbfig("diag_by_month.png", [Actual and lasso-predicted disruption rate by month, 2025.], height: afig, width: 75%) <fig:by-month>
]

#show: report.with(
  title: [Which flights will be badly disrupted?],
  subtitle: [Predicting major delays and cancellations at booking time],
  short-title: [Predicting flight disruption at booking time],
  course: [42.510 Statistical Learning for Data Science (LS02)],
  info: [
    Final report #h(1fr) 42.510 Statistical Learning for Data Science (LS02) \
    Group 5 members: An Yixuan 1011373 - Dang Viet Hoang 1011377 - Tran Bich Loan 1011380
  ],
  abstract: [
    We ask whether information available at booking can pick out non-stop flights that will leave 60 or more minutes late or be cancelled. The data are 402,652 flights between six major U.S. hubs in 2023--2025, about 10% of them disrupted. Simple rules, a lasso logistic regression and a random forest were built on 2023--2024 and tested once on 2025. Both models reach an AUC of 0.645, compared with 0.636 for the best simple rule (the past rate of the same route at the same hour). On routes with several flights a day, the flight the lasso rated safest was disrupted 4.4% of the time, compared with 10.1% for a random pick. Departure time and month are the most useful predictors. Bad days such as storms and outages cannot be foreseen at booking.
  ],
  bibliography: bibliography("refs.bib", title: "References", style: "ieee"),
  after-references: [
    *AI-use disclosure.* #todo[Temporary draft: check tools and dates.] We used Claude (Anthropic), through Claude Code, to help write and edit the report text, to write the plotting code for the figures, and to review our code and suggest fixes. The data loading, cleaning, features, models and evaluation were coded by the team. We reviewed and rewrote all AI-suggested code, and checked every number in the report against the notebook output. No confidential or personal data were uploaded to an AI service.
  ],
  appendix: appendix-content,
)

// =====================================================================
= Problem and relevance

When booking a flight, travellers can compare price and schedule, but they cannot see if the flight is going to be on time. A delay of an hour or more, or a cancellation, can mean a missed connection, extra cost and lost time. This project is for travellers choosing an airline and departure time, and asks:

#v(-0.5cm)

#quote(block: true)[For travellers, can a flight's scheduled details, the delay history of similar earlier flights and the typical weather at its airports help identify which flights are likely to depart 60 minutes or more late or be cancelled, for non-stop flights between six major U.S. airports, using 2023--2024 data to predict 2025?]

#v(-0.25cm)

This is a prediction study. A finding such as "evening flights are disrupted more often" tells a traveller which flights are riskier, but it does not show that moving a flight to the morning would make it safer.

*Target:* A flight counts as disrupted if it was cancelled or left 60 or more minutes after its scheduled time (`Cancelled` = 1 or `DepDelay` $>= 60$). We use the departure delay field because it is the first delay a traveller experiences, and it is recorded even for flights that were later diverted.

// =====================================================================
= Data curation

*Data source:*
- Flights: BTS Reporting Carrier On-Time Performance, Jan 2023 to Dec 2025, public domain @bts.
- Weather: NOAA hourly station data (GHCNh) at the six airports, 2023--2024, CC0 licence @noaa.

*Unit:* Each row is one scheduled non-stop flight between two of six large U.S. hubs. We chose airports with different weather:
- ORD (Chicago) and DEN (Denver): snow
- ATL (Atlanta): thunderstorms
- MIA (Miami): heat and hurricanes
- SFO (San Francisco): fog
- JFK (New York): a crowded Northeast airport with many competing airlines.
We kept every flight between these airports instead of taking a random sample, so each route keeps its full history. All 30 one-way routes appear in every year.

*Dataset construction:* We combined the 36 monthly BTS files and kept flights between the six airports: 402,652 flights, with no exact duplicate rows. Typical weather is the 2023--2024 average of the NOAA hourly records for each airport, month and hour. The data are split by year (@tab:split).

#figure(
  table(
    columns: (auto, 1fr, auto, auto),
    align: (left, left, right, right),
    table.header([*Year*], [*Use*], [*Flights*], [*Disrupted*]),
    [2023], [Training], [136,143], [9.7%],
    [2024], [Validation: comparing models and choosing settings], [133,325], [10.2%],
    [2025], [Final test, used once], [133,184], [10.3%],
  ),
  caption: [Split of the 402,652 flights by year.],
) <tab:split>

*Quality check:*
- `DepDelay` is missing for 4,538 flights (1.1%), but all of them are cancelled. Every other flight that operated has a departure delay.
- No flight left more than an hour early, and none has a zero distance.
- 23 flights left more than 25 hours late. We kept them, since they count as disrupted anyway.

*Limitations:*
- BTS covers only the larger airlines required to report, so some regional flights are missing, and six large hubs may not represent smaller airports.
- The 60-minute limit is our choice: a flight 59 minutes late counts as on time. A 30-minute limit is checked in @sec:results.
- Typical weather is the climate for that month and hour, not the forecast or the weather on the day.
- Each row is a flight, not a passenger, so we cannot tell how many people a disruption affected or who missed a connection.

// =====================================================================
= Exploratory analysis

#grid(
  columns: (1fr, 1fr),
  gutter: 0.8em,
  [#nbfig("eda_b1_rate_by_hour.png", [Share of flights disrupted by scheduled departure hour, 2023--2024.]) <fig:hour>],
  [#nbfig("eda_b7a_hour_month_heatmap.png", [Share of flights disrupted by departure hour and month, 2023--2024.]) <fig:heatmap>],
)

The three findings that shaped the methods most, all from 2023--2024:
- *Class balance.* Only 9.9% of flights were disrupted, and most of these were long delays: cancellations were about 1.2% of flights, half of them put down to the airline and 40% to weather (@fig:cancel). Calling every flight "on time" would be 90% accurate and catch nothing, so we judge models by AUC, precision and recall, and set the flagging cut-off by cost.
- *Time of day and season.* Later flights are disrupted more often: about 4% of 5 AM departures compared with 17.5% at 7 PM, and no flights leave between 2 and 4 AM (@fig:hour). Summer is the worst season (July about 17%) and autumn the best (October and November about 5%, @fig:month). Summer evenings are worst of all, above 25% (@fig:heatmap). Departure time and month therefore became the main predictors.
- *Bad days.* The worst 5% of days hold 15.5% of all disruptions, about 3 times their proportion. The worst was in 19 July 2024, during the CrowdStrike software outage, with 64.5% of flights disrupted (@fig:daily). Because many flights fail together on such days, past rates count only earlier days, and small differences between models should be treated with caution.

// =====================================================================
= Methods and validation <sec:methods>

*Split design.* The models are meant for future flights, so we test them that way: train on 2023, choose settings on 2024, then refit on 2023--2024 and score 2025 once, after every choice was fixed.

The models use:
- Schedule: departure time, month, day of week and whether the date is within two days of a public holiday. The logistic model gets departure time in five blocks (early 5--8, midday 9--14, afternoon 15--18, evening 19--20, late night 21--4), while the random forest gets the exact hour.
- Airports and airline: origin, destination and airline, with four small airlines merged into "Other".
- Track record: how often similar flights were disrupted on earlier days, for the same route, the same airline at the same airport (some airlines do badly at one airport only, @fig:airline-origin), and the same airport at the same hour. A group with few earlier flights gives an unreliable rate, so we blend it with the overall 2023 rate $bar(p)$:
  $ hat(r) = (k + m bar(p)) / (n + m), quad m = 50, $
  where $n$ is the number of earlier flights in the group and $k$ how many were disrupted. Once a group has more than 50 earlier flights, its own record counts for more than the overall rate.
- Typical weather data at the origin and destination for that month and hour.

Mod do not use:
- Anything known only after booking: actual departure time, arrival delay, cancellation details and delay causes. For 2025 flights, track records stop at the end of 2024.
- Distance and scheduled flight time, because the route almost fixes them.
- Year, because the training data contain no 2025 flights.
- Each flight number's own history, because 27% of 2025 flights have no earlier record under the same number (compared with 1--2% in 2023--2024).

*Baseline.* The models have to beat simple rules:
- (A) "Book early": rank flights by departure hour and flag those leaving at 3 PM or later.
- (B1) The track record of the route.
- (B2) The track record of the same route at the same hour.
- (C) The same score for every flight: the minimum any method should beat.
- (D) A plain logistic regression on departure hour, month and origin airport.

*Competing tools.* Both use scikit-learn @sklearn, and data handling uses polars @polars.
- Lasso logistic regression @tibshirani gives each predictor a weight that shows how strongly it goes with higher or lower odds of disruption. Its penalty sets weak predictors to zero, and the penalty strength is chosen by three-fold cross-validation within the training data.
- The random forest @breiman averages 300 decision trees, each leaf holding at least 50 flights. It finds combinations such as "summer evening" without being told, but its reasoning is harder to read.
Extra settings were kept only if they raised 2024 AUC by at least 0.001. The track record of the airport at the same hour raised it from 0.667 to 0.670 and was kept. A summer-evening term (0.667) and giving disrupted flights extra weight during fitting (+0.0008) were dropped.

*Assumptions.* The lasso assumes each predictor adds its own amount to the odds of disruption, which is why departure time enters in blocks and a summer-evening term had to be tested separately. The forest does not need this. Both models assume that patterns seen in 2023--2024 still hold in 2025.

*Metrics.* Each method gives every flight a risk score.
- AUC: the chance that a randomly chosen disrupted flight scores higher than a randomly chosen on-time one. A value of 0.5 is guessing and 1 is perfect.
- Precision: the share of flagged flights that were disrupted. Recall: the share of disrupted flights that were flagged.
- Top-10% rate: the disruption rate among the 10% of flights a method rates riskiest.
- Cut-off for flagging: a fixed 0.5 suits a 10% outcome poorly. We count a missed disruption as 5 times as costly as a false alarm (a miss means lost hours and plans, while a false alarm means a less convenient flight), pick the cut-off with the lowest total cost on 2024 (0.16 for the lasso, 0.17 for the forest, @fig:cost) and apply it unchanged to 2025. Costs of 3 and 10 are checked too.
- Traveller's choice: on each route and day with at least two flights, each method picks the flight it rates safest, and we count how often that flight was not disrupted.

// =====================================================================
= Results <sec:results>

#figure(
  table(
    columns: (1fr, auto, auto, auto, auto, auto, auto),
    align: (left, center, center, center, center, center, center),
    table.header([*Method*], [*AUC 2024*], [*AUC 2025*], [*Precision*], [*Recall*], [*Flagged*], [*Top-10% rate*]),
    [C. Same score for every flight], [0.500], [0.500], [--], [0%], [0%], [10.3%],
    [A. Book early (flag 3 PM or later)], [0.615], [0.626], [14.9%], [58.4%], [40.3%], [14.5%],
    [B1. Route track record], [0.545], [0.542], [--], [0%], [0%], [12.1%],
    [B2. Route-by-hour track record], [0.635], [0.636], [18.7%], [10.2%], [5.6%], [18.1%],
    [D. Logistic: hour, month, origin], [0.648], [0.623], [19.6%], [26.7%], [14.0%], [21.4%],
    [Lasso logistic regression], [0.670], [0.645], [20.4%], [29.1%], [14.7%], [22.0%],
    [Random forest], [0.670], [0.645], [21.1%], [28.1%], [13.7%], [23.0%],
  ),
  caption: [Results on 2025 (133,184 flights, 10.3% disrupted). AUC 2024 is from models fit on 2023. Precision, recall and the share flagged use the cut-off chosen on 2024 with a miss costing 5 false alarms. B1 flags no flight at its cut-off.],
) <tab:results>

*Out-of-sample comparisons.*
- Both models reach an AUC of 0.645 on 2025 (@fig:roc). The best rule on 2025 is B2 (0.636), while D, the best rule on 2024, falls to 0.623. The gain over B2, 0.009, is small.
- The gain is clearer among the riskiest flights: 22--23% of the 10% the models rate riskiest were disrupted, compared with 18.1% for B2. The disruption rate rises steadily from the safest to the riskiest tenth of flights (@fig:deciles).
- The forest is no better than the lasso, so the easier-to-read lasso is enough.
- Traveller's choice (10,950 route-days in 2025): the flight the lasso rated safest was disrupted 4.4% of the time, compared with 5.0% for B2, 5.4% for the earliest flight and 10.1% for a random pick.

#grid(
  columns: (1fr, 1fr),
  gutter: 0.8em,
  [#nbfig("test_roc.png", [ROC curves on 2025, with AUC in brackets.]) <fig:roc>],
  [#nbfig("test_deciles.png", [Disruption rate by risk decile, 2025 (10 = riskiest tenth of flights).]) <fig:deciles>],
)

Departure time and month are the most useful predictors. In the lasso, with other predictors held fixed, an early (5--8 AM) departure has 0.44 times the odds of disruption of an evening (7--8 PM) one, July 3.5 times the odds of October, and Frontier (F9) 1.8 times the odds of Delta (DL), as shown in @fig:coefs and @fig:airline. In the forest, shuffling departure hour lowers AUC the most (by 0.026), then month (0.018) and the airport-by-hour track record (0.012), as shown in @fig:importance. The route's own track record adds almost nothing, in line with B1's AUC of 0.54 and the small spread between routes (@fig:route), and the lasso kept 57 of its 60 predictors. Typical weather also adds almost nothing: without it, the 2024 AUC is 0.669 instead of 0.670 for the lasso, and 0.671 instead of 0.670 for the forest.

*Uncertainty.* We report 2025 results as single values, without intervals. Because bad days hit many flights at once, the 133,184 test flights carry less independent information than their number suggests, so a 0.009 AUC gap is not firm evidence on its own.

*Diagnostics.*
- Calibration: for the riskier half of flights, predicted risks match observed rates. The safest tenth is underestimated: predicted 2.5%, observed 4.6% (@fig:calib).
- Late 2025: the model expected November and December to be quiet (4.9% and 7.0% predicted), but 10.8% and 13.9% of flights were disrupted, and it caught under 7% of those disruptions (@fig:by-month).
- Bad days: the worst 5% of 2025 days hold 16.5% of all missed disruptions. On 7 December 2025, when 39% of flights were disrupted, the lasso missed 138 of 144.
- Groups: by airport, AUC ranges from 0.62 (ORD, SFO) to 0.67 (ATL). The most confident false alarms are Frontier flights between Miami and Atlanta on June afternoons, rated at about 45% risk.
- Sensitivity: with a 30-minute limit the lasso AUC is 0.647, and without cancellations it is 0.650. In both cases the models stay ahead of B2 and D. The cost assumption matters more (@fig:cost): if a miss costs 10 false alarms, the lasso flags half of all flights and B2 has a slightly lower cost per flight (0.759 compared with 0.765). If a miss costs 3, the lasso flags 2% of flights and catches 6% of disruptions.

// =====================================================================
= Discussion

*Answer.* A flight's scheduled details, the track record of similar earlier flights and the typical weather at its airports do help identify which flights are likely to leave 60 or more minutes late or be cancelled, but only modestly. On 2025 flights, the lasso and the random forest ranked flights better than every simple rule (AUC 0.645, compared with 0.636 for the best rule, the route-by-hour track record, @tab:results and @fig:roc). The gap is small, and whether the models also have the lowest cost depends on how costly a missed disruption is assumed to be. Most of the predictive power comes from departure time, month and the airport-by-hour track record, while typical weather adds almost nothing.

The models are most useful when choosing between flights on the same route and day: the flight the lasso rated safest was disrupted 4.4% of the time, compared with 10.1% for a random pick.

*Practical meaning.* At the chosen cut-off the lasso flags 15% of 2025 flights. One in five of them was disrupted, twice the average, and together they include 29% of all disruptions. A traveller who avoided every flagged flight would have avoided about three in ten disruptions while giving up one flight in seven (@fig:deciles). Most of the predictive power comes from timing: early departures and the autumn months are the safest (@fig:hour, @fig:month).

*Failures.* One-off system-wide events cannot be predicted from booking-time information: the CrowdStrike outage (July 2024), the failure of the FAA's pilot-notice (NOTAM) system (January 2023) and winter storms, which appear as the spikes in @fig:daily. The late-2025 misses also show that a seasonal pattern learned from two years does not always repeat (@fig:by-month).

*Ethics.* The data are public flight records with no personal information, and the predictions are about flights, not people.

A high rate does not show that an airline or airport is to blame, since it may simply serve riskier routes or times of day. A public tool built on this work should show risk next to price and schedule and leave the booking decision to the traveller.

*Next step.* Add more airports and training years, and test whether short-range weather forecasts help travellers who book close to departure.

// =====================================================================
= Reproducibility and contributions

Everything in the submitted project folder:
- `README.md`: how to install the packages and run the notebooks.
- `analysis/`: notebooks `00_get_data` to `07_diagnosis`, run in order, with shared code in `helpers.py` and settings and the configurations in `config.py`.
- `data_raw/`: the BTS and NOAA files, downloaded by `00_get_data` (not uploaded here).
- `data_processed/`: cleaned data and the data passed between notebooks, such as model features and predictions.
- `results/`: results from EDA and modeling and analysis.
- `figures/`: figures folder.

*Contributions.* All members interpreted the results and reviewed the report.
- An Yixuan: data collection, data cleaning and quality checks, and baselines.
- Dang Viet Hoang: exploratory analysis, feature engineering, costs of mistakes, threshold selection and the traveller's choice evaluation.
- Tran Bich Loan: modelling, validation, diagnostics and sensitivity checks.
