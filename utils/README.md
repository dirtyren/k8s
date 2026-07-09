# Karpenter NodePool Workload Allocator User Guide

The `nodepool-allocation.sh` script is a diagnostic utility designed for Kubernetes operators running **Karpenter** for node autoscaling. It provides a human-readable, node-by-node breakdown of running workloads on any specific Karpenter NodePool.

---

## Why Use This Utility?

When troubleshooting or optimizing clusters, standard commands like `kubectl get pods -o wide` only show the raw pod name, which is often a randomly-generated hash from a `ReplicaSet`. 

This script:
1. **Aggregates nodes** belonging to a specific Karpenter NodePool.
2. **Scans all pods** running on each matching node.
3. **Trace-resolves parent owners** (e.g., resolving `ReplicaSet` -> `Deployment`).
4. **Formats the output** in a beautifully-aligned, color-coded table.

---

## How It Works

The script executes in 5 logical stages for every node:

```mermaid
graph TD
    A[Get Nodes for NodePool] --> B[For Each Node: Print Instance Type & Name]
    B --> C[Get Pods on Node]
    C --> D[Resolve Owner Reference]
    D -->|Is ReplicaSet?| E[Trace back to Deployment]
    D -->|Is Standalone?| F[Default to Pod]
    D -->|Other Controller?| G[Use Owner Kind e.g., StatefulSet/DaemonSet]
    E --> H[Print Formatted Row]
    F --> H
    G --> H
```

1. **Node Filtering**: Queries Kubernetes API to find all nodes with the label `karpenter.sh/nodepool=<TARGET_NODEPOOL>`.
2. **Metadata Extraction**: Gathers the cloud instance type (e.g., `m5.xlarge`, `c6i.2xlarge`) and node name.
3. **Pod Inventory**: Scans all active namespaces on that node to collect running pods.
4. **Owner Reference Trace**:
   - Checks `.metadata.ownerReferences` to find the parent object.
   - If the parent is a `ReplicaSet`, it performs a secondary lookup to resolve the parent `Deployment`.
   - If no owner reference is present, it falls back to listing the raw `Pod` name.
5. **Tabular Formatting**: Uses the terminal tool `column -t` to produce a perfectly-aligned grid across all columns.

---

## Prerequisites

Before running the script, ensure you have:
- **Terminal utilities**: `bash`, `printf`, `cut`, `sed`, `column` (standard on macOS and Linux).
- **kubectl**: Active, configured, and authenticated with permissions to read `nodes`, `pods`, and `replicasets` across all namespaces.
- **Karpenter NodePools**: An existing, active Karpenter installation with labeled nodes.

---

## Usage

### 1. Configuration
Open `utils/nodepool-allocation.sh` and set the `TARGET_NODEPOOL` variable on line 2 (or 3) to the exact name of the Karpenter NodePool you wish to target. 

For example, to target a nodepool named `metrics-techinfra-backend`:
```bash
TARGET_NODEPOOL="metrics-techinfra-backend"
```

### 2. Running the Script
Execute the script from your terminal:
```bash
bash utils/nodepool-allocation.sh
```

---

## Sample Output

When executed successfully, you will see output structured similarly to the following (colorized in supporting terminals):

```text
[m5.xlarge] Pool: metrics-techinfra-backend | Node: ip-10-0-12-84.ec2.internal
  WORKLOAD TYPE  NAMESPACE     NAME
  -------------  ---------     ----
  ├── Deployment  monitoring    prometheus-operator
  ├── Deployment  monitoring    grafana
  ├── DaemonSet   kube-system   aws-node
  ├── DaemonSet   kube-system   kube-proxy
  ├── Pod         default       adhoc-test-pod

[m5.2xlarge] Pool: metrics-techinfra-backend | Node: ip-10-0-12-115.ec2.internal
  WORKLOAD TYPE  NAMESPACE     NAME
  -------------  ---------     ----
  ├── StatefulSet monitoring    alertmanager-main
  ├── DaemonSet   kube-system   aws-node
  ├── DaemonSet   kube-system   kube-proxy
  ├── Deployment  logging       fluent-bit
```

---

## Troubleshooting

### No nodes returned / Empty output
* **Cause**: Either the `TARGET_NODEPOOL` does not exist, or there are currently no active nodes launched under that pool.
* **Solution**: Check your nodepools via `kubectl get nodepool` and ensure nodes are currently running:
  ```bash
  kubectl get nodes -l karpenter.sh/nodepool=<YOUR_NODEPOOL_NAME>
  ```

### Permission Errors (`forbidden`)
* **Cause**: Your current `kubectl` context does not have cluster-wide read access.
* **Solution**: Ensure your role/role-binding permits listing `nodes` cluster-wide, and `pods` / `replicasets` across all namespaces (`-A`).

### Misaligned Columns
* **Cause**: The `column` command on your system operates differently or is missing.
* **Solution**: The script relies on standard BSD/GNU `column` with `-t` and `-s $'\t'`. If you are in a minimal Docker environment, install the `util-linux` package.

---

## Advanced Tip: Environment Variable Override

If you prefer not to edit the file every time, you can modify line 2 in `utils/nodepool-allocation.sh` to support environment variable overrides:

```bash
TARGET_NODEPOOL="${TARGET_NODEPOOL:-metrics-techinfra-backend}"
```

Once modified, you can run the script dynamically from your terminal:
```bash
TARGET_NODEPOOL="events-observableingress-backend" bash utils/nodepool-allocation.sh
```
