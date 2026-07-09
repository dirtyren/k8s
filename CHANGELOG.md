# Changelog

All notable changes to this project will be documented in this file.

---

## [Unreleased] - 2026-07-09

### Added
- **Repository Documentation**: Created the root `README.md` with complete project structure and utility descriptions.
- **Karpenter NodePool User Guide**: Created `utils/README.md` as an in-depth operator guide for `nodepool-allocation.sh`. Includes pre-requisites, step-by-step logic, sample output, troubleshooting, and a Mermaid flow diagram showing how pod owners are trace-resolved to Deployments.
- **Metric Cardinality Analyzer (`utils/metric-cardinality.sh`)**: Added a Bash script to query Prometheus/VictoriaMetrics TSDB stats and list active metrics sorted descending by cardinality in the last 2 minutes. Defaults to a mock local URL (`http://localhost:8428`) but accepts custom URL inputs as parameters.
- **Top Metrics Label Inspector (`utils/top-metrics-labels.sh`)**: Added a script to find the top $N$ highest-cardinality metrics and list their active label keys in a hierarchical tree format.
- **Label Unique Values Counter**: Patched `top-metrics-labels.sh` to also query the number of unique values for each label using the Prometheus `/api/v1/label/<label_name>/values` API (filtered by metric and the 2-minute time window).
- **CLI Options & Arguments Support**: Enhanced `top-metrics-labels.sh` with robust option flag parsing:
  - `-l, --limit <num>`: Limit of top metrics to inspect (now defaults to `10`).
  - `-n, --no-values`: Disable unique value count lookup for extremely fast, key-only listing.
  - `-h, --help`: Detailed built-in help block.
- **Documentation Updates**: Updated root `README.md` to detail all three utilities along with the new CLI flags and parameters.
