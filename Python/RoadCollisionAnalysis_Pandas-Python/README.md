# Road Collision Analysis (pandas & NumPy)

An individual project that cleans, merges and analyses UK road collision
data (2023) from two files: collision-level records and vehicle-level
records. Everything runs from one Jupyter notebook, top to bottom.
Completed in the Master of Data Analytics program at the University of
Niagara Falls Canada.

Notebook: [`road_collision_analysis.ipynb`](road_collision_analysis.ipynb)

## What the notebook does

| Step | Work |
|------|------|
| 1. Load and inspect | Shapes, data types and missing values for 8,160 collision records (44 columns) and 14,558 vehicle records (32 columns) |
| 2. Clean | Removes 160 duplicate rows; sets invalid severity codes, negative codes, impossible speed limits, outlier casualty counts and implausible driver ages to missing, all in code so the notebook reruns from the raw files |
| 3. Filter and summarise | Valid severity only, top 10 collisions by casualties, collisions per police force |
| 4. Grouped analysis | Safety score (4 minus severity) by police force, and by year and force |
| 5. Severity and size filters | Serious or fatal multi-casualty collisions, single-casualty slight collisions, high adjusted-severity collisions |
| 6. NumPy | Covariance of speed limit and casualties, percentiles, share of collisions with 2+ casualties |
| 7. Derived column | `multi_vehicle_collision` flag |
| 8. Vehicle analysis | Driver age and collision counts by vehicle type |
| 9. Merge | Collision and vehicle data joined on `collision_index`; median and spread of driver age by force; pivot of vehicle records by force and vehicle type |
| 10. Final answer | Summary table of the multi-vehicle collision rate by police force, saved as a CSV |

## Key finding
In every police force, more than half of collisions involved two or more
vehicles, from roughly 57% to roughly 80%.

![Multi-vehicle collisions by police force](outputs/multi_vehicle_by_force.png)

## Project structure

    road_collision_analysis.ipynb      the analysis
    datasets/
        road_collision_2023.csv        collision-level input (course-provided)
        road_vehicle_2023.csv          vehicle-level input (course-provided)
        analysis_result_road_safety_by_force.csv   output written by the notebook
    outputs/
        multi_vehicle_by_force.png     chart of the final results

## Data
The two input files are course-provided UK road collision data for 2023 and
are included in `datasets/` so the notebook runs as-is. The raw files contain
data quality problems on purpose (duplicates, invalid codes, implausible
values), which the notebook cleans in code.

## How to run
1. Clone this repository and open the project folder.
2. Install the requirements with `pip install pandas numpy jupyter`.
3. Start Jupyter from this folder, open `road_collision_analysis.ipynb` and run
   all cells. The paths are relative (`datasets/...`).

The last cell writes `datasets/analysis_result_road_safety_by_force.csv`.

## Tools
Python, pandas, NumPy, Jupyter Notebook