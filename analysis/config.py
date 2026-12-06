from pathlib import Path

ROOT_PATH = Path(__file__).resolve().parents[1]

RAW_PATH = ROOT_PATH / "data_raw"
CLEANED_PATH = ROOT_PATH / "data_processed"   # cleaned data and model inputs/outputs
RESULTS_PATH = ROOT_PATH / "results"          # tables behind the report
FIG_PATH = ROOT_PATH / "figures"

for d in (RAW_PATH / "weather", CLEANED_PATH, RESULTS_PATH, FIG_PATH):
    d.mkdir(parents=True, exist_ok=True)

SEED = 43     # same random seed for everyone

AIRPORTS = ["ORD", "ATL", "DEN", "SFO", "MIA", "JFK"]

# BTS columns to read
# Result columns, should not use in model: DepDelay, Cancelled, CancellationCode, Diverted
KEEP_COLS = [
	"Year", "Quarter", "Month", "DayofMonth", "DayOfWeek",
	"FlightDate", "Reporting_Airline",
	"Flight_Number_Reporting_Airline", "Tail_Number",
    "OriginAirportID", "Origin", "OriginState",
	"DestAirportID", "Dest", "DestState",
    "CRSDepTime", "CRSArrTime",
	"DepTimeBlk", "ArrTimeBlk",
	"CRSElapsedTime",
    "Distance", "DistanceGroup",
	"DepDelay", "Cancelled", "CancellationCode", "Diverted"
]

# NOAA weather station at each airport (station code, timezone)
STATIONS = {
    "ORD": ("USW00094846", "America/Chicago"),
    "ATL": ("USW00013874", "America/New_York"),
    "DEN": ("USW00003017", "America/Denver"),
    "SFO": ("USW00023234", "America/Los_Angeles"),
    "MIA": ("USW00012839", "America/New_York"),
    "JFK": ("USW00094789", "America/New_York"),
}
