#!/bin/bash
# teardown.sh — removes all platform-demo resources from the cluster
# Usage: ./scripts/teardown.sh

set -e

echo "Removing k8s-platform-demo resources..."
kubectl delete namespace platform-demo --ignore-not-found=true
echo "Done. All resources in the platform-demo namespace have been removed."
