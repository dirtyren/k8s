# Kubernetes Utilities

A collection of lightweight, high-utility scripts for managing, inspecting, and troubleshooting Kubernetes clusters.

## Project Structure

```text
.
└── utils/
    ├── nodepool-allocation.sh  # Inspects workloads running on nodes of a Karpenter NodePool
    ├── metric-cardinality.sh   # Analyzes and lists metric cardinality in descending order
    ├── top-metrics-labels.sh   # Finds top high-cardinality metrics and lists their active labels
    └── README.md               # Detailed User Guide for nodepool-allocation.sh
```

## Utilities Included

### 📊 Karpenter NodePool Workload Allocator (`utils/nodepool-allocation.sh`)

This utility allows cluster operators to inspect which workloads (Deployments, StatefulSets, DaemonSets, standalone Pods, etc.) are currently scheduled on nodes belonging to a specific Karpenter `NodePool`. 

Rather than just listing raw pods, it trace-resolves parent controller references (e.g. mapping `ReplicaSet` owners back to their parent `Deployment`), giving you a high-level logical view of your resource allocation.

For full details on how to configure and run this utility, check out the **[Nodepool Allocation User Guide](utils/README.md)**.

### 📈 Metric Cardinality Analyzer (`utils/metric-cardinality.sh`)

This utility retrieves TSDB status statistics from Prometheus/VictoriaMetrics and lists the cardinality (active unique series count) for all metrics over the last 2 minutes, ordered from highest to lowest. It is helpful for detecting high-cardinality spikes in real-time.

### 🏷️ Top Metrics Label Inspector (`utils/top-metrics-labels.sh`)

This utility identifies the top $N$ highest-cardinality metrics (highest unique active time series count) from Prometheus/VictoriaMetrics, and retrieves the complete set of active label keys for each of these metrics, along with unique values counts.

It supports options to configure limit size and toggle unique values lookups:
- `-l, --limit <num>`: Limit of top metrics to inspect (defaults to `10`).
- `-n, --no-values`: Disable querying unique value counts per label (extremely fast mode).




## Quick Start

1. **Configure the target NodePool**  
   Open `utils/nodepool-allocation.sh` and set the `TARGET_NODEPOOL` variable to your desired Karpenter nodepool name:
   ```bash
   TARGET_NODEPOOL="your-nodepool-name"
   ```

2. **Run the script**  
   Execute the script directly with your cluster context configured:
   ```bash
   bash utils/nodepool-allocation.sh
   ```

## Prerequisites

- **`kubectl`** configured and authenticated to your target Kubernetes cluster.
- **Karpenter** active in your cluster (with at least one active NodePool).
- Standard UNIX utilities: `printf`, `cut`, and `column` (pre-installed on macOS/Linux).

---
*For issues, enhancements, or contributions, please open a pull request or file an issue.*
