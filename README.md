# Spark Analytics on Competitive Programming Data (Hive + LLM SQL + ML)

This repository is a self-contained data engineering + analytics demo using **Apache Spark** to explore competitive programming problems and solutions from the **DeepMind CodeContests** dataset. It shows an end-to-end workflow:

- load semi-structured data (JSONL/CSV) into Spark
- persist key datasets as **Hive tables** (with HDFS-backed warehouse)
- optimize queries with **bucketing** and **caching**
- build a tiny **natural-language-to-SQL** interface using the **Gemini API**
- train and evaluate **decision tree regression** models with PySpark ML

The main analysis is performed in a Jupyter notebook, which runs against a small Dockerized Spark + HDFS stack.

---

## What you can do with this repo

### Data modeling & SQL
- Write `problems` and `solutions` into Hive tables for convenient SQL querying.
- Use temp views for lightweight CSV reference tables (languages, tags, sources, tests).
- Perform joins where the main tables store many IDs that need lookup tables to interpret.

### Performance experiments
- Inspect query plans (`EXPLAIN`) to see when Spark shuffles data.
- Use bucketing on `solutions.language` to understand how Spark can reduce shuffles for group-by style workloads.
- Measure the effect of caching on repeated computations.

### Natural language analytics (LLM → Spark SQL)
- Ask questions in English and have an LLM produce executable Spark SQL.
- Run the generated query and return a numeric result programmatically.

### ML modeling with PySpark
- Train a decision tree regressor to estimate Codeforces `cf_rating` where missing.
- Evaluate how tree depth affects overfitting via R² on train vs test.

---

## Dataset

This project uses the **DeepMind CodeContests** dataset hosted on Hugging Face. A helper script downloads and splits it into:

- `problems.jsonl`
- `solutions.jsonl`

Additional reference data (CSV) is used for joins and lookups:
- `languages.csv`
- `problem_tests.csv`
- `sources.csv`
- `tags.csv`

> Recommended: do not commit large dataset files to the repository. The included `.gitignore` should exclude these artifacts.

---

## Stack

- **Apache Spark** (SQL + DataFrame + RDD APIs)
- **HDFS** (for the Spark warehouse and input data)
- **Hive metastore support** (via `enableHiveSupport()` for Spark SQL tables)
- **JupyterLab** (interactive notebook)
- **Gemini API** (optional; for English → SQL functionality)
- **PySpark ML** (DecisionTreeRegression)

Everything runs locally through Docker containers.

---

## Repository layout

```text
.
├── build.sh
├── docker-compose.yml
├── get_data.py
├── .gitignore
├── p5-base.Dockerfile
├── notebook.Dockerfile
├── namenode.Dockerfile
├── datanode.Dockerfile
├── boss.Dockerfile
├── worker.Dockerfile
└── nb
    ├── p5.ipynb
    └── data
        ├── problems.jsonl            # generated (ignored)
        ├── solutions.jsonl           # generated (ignored)
        ├── languages.csv
        ├── problem_tests.csv
        ├── sources.csv
        └── tags.csv
```

---

## Setup

### 1) Install data download dependency (host)

```bash
pip3 install datasets==3.3.2
```

Create the notebook data directory:

```bash
mkdir -p nb/data
```

Download and prepare the dataset:

```bash
python3 get_data.py
```

This should populate `nb/data/` with JSONL files for problems/solutions.

---

## Build the Docker images

You can build images individually:

```bash
docker build . -f p5-base.Dockerfile -t p5-base
docker build . -f notebook.Dockerfile -t p5-nb
docker build . -f namenode.Dockerfile -t p5-nn
docker build . -f datanode.Dockerfile -t p5-dn
docker build . -f boss.Dockerfile -t p5-boss
docker build . -f worker.Dockerfile -t p5-worker
```

Or use the included helper script:

```bash
bash build.sh
```

---

## Start the mini-cluster

If you want to use the natural-language-to-SQL feature, set a Gemini API key:

```bash
export GEMINI_API_KEY="your-api-key-here"
```

Then bring up the stack:

```bash
export PROJECT=p5
docker compose up -d
```

---

## Open JupyterLab

Once the notebook container is running, open:

- `http://127.0.0.1:5000/lab`

Then open `nb/p5.ipynb`.

---

## Load data into HDFS

From within the notebook, run this in a shell cell (or terminal inside Jupyter):

```bash
hdfs dfs -D dfs.replication=1 -cp -f data/*.jsonl hdfs://nn:9000/
hdfs dfs -D dfs.replication=1 -cp -f data/*.csv hdfs://nn:9000/
```

---

## Spark session

The notebook is configured to create a Spark session with Hive support:

```python
from pyspark.sql import SparkSession

spark = (SparkSession.builder.appName("spark-analytics")
         .master("spark://boss:7077")
         .config("spark.executor.memory", "1G")
         .config("spark.sql.warehouse.dir", "hdfs://nn:9000/user/hive/warehouse")
         .enableHiveSupport()
         .getOrCreate())
```

Typical workflow:
1. Read `problems.jsonl` and `solutions.jsonl` from HDFS into DataFrames.
2. Write them to Hive tables (`problems`, `solutions`).
3. Bucket `solutions` by `language` (e.g., 4 buckets) to explore performance impacts.
4. Create temp views from the CSV reference data for easy joins.

---

## Query optimization experiments

### Bucketing + GROUP BY
A common experiment is grouping `solutions` by `language`:

```sql
SELECT language, COUNT(*)
FROM solutions
GROUP BY language
```

Use `EXPLAIN` (or `.explain(True)`) to inspect whether Spark performs an `Exchange`/shuffle and whether Spark recognizes the table as bucketed.

### Caching impact
To see caching benefits:
1. filter a large table (e.g., `problem_tests` subset)
2. compute aggregates multiple times
3. cache and repeat
4. compare timings

---

## Natural language → Spark SQL (Gemini)

This repo includes a pattern for implementing:

```python
def human_query(english_question) -> int:
    ...
```

The function:
1. builds a prompt containing:
   - the English question
   - available table/view schemas
   - strict response formatting rules (return **only SQL**)
2. calls Gemini with `temperature=0` for determinism
3. extracts the SQL
4. runs `spark.sql(sql)` and returns a numeric result

Example questions:
- “How many JAVA solutions are there?”
- “What is the maximum memory limit in bytes?”

---

## ML demo: estimating Codeforces difficulty

The dataset contains `cf_rating` for some Codeforces problems, but not all. A simple modeling task is:

- train a decision tree regressor using features such as:
  - `difficulty`
  - `time_limit`
  - `memory_limit_bytes`
- predict `cf_rating` where missing
- evaluate how tree depth affects R² and overfitting

---

