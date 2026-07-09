# Set your specific Karpenter NodePool name here
TARGET_NODEPOOL="metrics-techinfra-backend"
TARGET_NODEPOOL="events-observableingress-backend"


#kubectl get nodes -l karpenter.sh/nodepool=$TARGET_NODEPOOL -o jsonpath='{range .items[*]}{.metadata.labels.node\.kubernetes\.io/instance-type}{"\t"}{.metadata.labels.karpenter\.sh/nodepool}{"\t"}{.metadata.name}{"\n"}{end}' 2>/dev/null | sort | while read -r itype np node; do
  
  # If no nodes are found for that pool, the loop won't execute
#  echo -e "\n\033[1;36m[$itype]\033[0m Pool: \033[1;33m$np\033[0m | Node: $node"
  
  # Fetch and indent the workloads running on this specific node
#  kubectl get pods -A --field-selector spec.nodeName="$node" -o custom-columns=NAMESPACE:.metadata.namespace,POD:.metadata.name --no-headers | sed 's/^/  ├── /'
#done

# 1. Get nodes matching the target Karpenter nodepool
kubectl get nodes -l karpenter.sh/nodepool=$TARGET_NODEPOOL -o jsonpath='{range .items[*]}{.metadata.labels.node\.kubernetes\.io/instance-type}{"\t"}{.metadata.labels.karpenter\.sh/nodepool}{"\t"}{.metadata.name}{"\n"}{end}' 2>/dev/null | sort | while read -r itype np node; do
  
  # Clean terminal formatting using printf instead of echo -e
  printf "\n\033[1;36m[%s]\033[0m Pool: \033[1;33m%s\033[0m | Node: %s\n" "$itype" "$np" "$node"
  printf "  \033[1;30mWORKLOAD TYPE\tNAMESPACE\tNAME\033[0m\n"
  printf "  \033[1;30m-------------\t---------\t----\033[0m\n"

  # 2. Get all pods running on this specific node and loop through them
  kubectl get pods -A --field-selector spec.nodeName="$node" -o jsonpath='{range .items[*]}{.metadata.namespace}{"\t"}{.metadata.name}{"\n"}{end}' | while read -r ns pod; do
    if [ -n "$pod" ]; then
      
      # 3. Fetch the owner kind and name
      owner_info=$(kubectl get pod "$pod" -n "$ns" -o jsonpath='{.metadata.ownerReferences[0].kind}{"\t"}{.metadata.ownerReferences[0].name}' 2>/dev/null)
      owner_kind=$(echo "$owner_info" | cut -f1)
      owner_name=$(echo "$owner_info" | cut -f2)

      # 4. If it's a ReplicaSet, trace it back up to the Deployment
      if [ "$owner_kind" = "ReplicaSet" ]; then
        dep_info=$(kubectl get rs "$owner_name" -n "$ns" -o jsonpath='{.metadata.ownerReferences[0].kind}{"\t"}{.metadata.ownerReferences[0].name}' 2>/dev/null)
        dep_kind=$(echo "$dep_info" | cut -f1)
        if [ "$dep_kind" = "Deployment" ]; then
          owner_kind="Deployment"
          owner_name=$(echo "$dep_info" | cut -f2)
        fi
      fi

      # 5. Default back to "Pod" if there's no owner reference (standalone pod)
      if [ -z "$owner_kind" ]; then
        owner_kind="Pod"
        owner_name="$pod"
      fi

      # Print the results nicely aligned using printf
      printf "  ├── %s\t%s\t%s\n" "$owner_kind" "$ns" "$owner_name"
    fi
  done | column -t -s $'\t'
done
