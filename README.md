# k8s-platform-demo

A production-style Kubernetes platform deployment demonstrating core SRE and cloud engineering patterns. Built to showcase hands-on Kubernetes skills across workload management, security hardening, autoscaling, and network segmentation.

## What This Demonstrates

| Kubernetes Concept | Implementation |
|---|---|
| Workload management | Deployment with rolling update strategy |
| Service discovery | ClusterIP Service with label selectors |
| Configuration management | ConfigMap + Secret injection |
| Autoscaling | HorizontalPodAutoscaler (CPU + memory) |
| Network security | NetworkPolicy with default-deny-all |
| RBAC | Least-privilege ServiceAccount + Role |
| Health management | Liveness and readiness probes |
| Container security | Non-root user, read-only filesystem, dropped capabilities |
| CI/CD | GitHub Actions — manifest validation + Docker build |

## Architecture

```
                    ┌─────────────────────────────────────┐
                    │         platform-demo namespace       │
                    │                                       │
  External Traffic  │   ┌─────────┐     ┌─────────────┐   │
  ────────────────► │   │ Service │────►│   Pod 1     │   │
  (port-forward     │   │ ClusterIP│    │   Pod 2     │   │
   in local demo)   │   └─────────┘    │   Pod 3     │   │
                    │        ▲          └─────────────┘   │
                    │        │                ▲            │
                    │   ┌────┴────┐      ┌────┴────┐      │
                    │   │   HPA   │      │ConfigMap│      │
                    │   │ 2-10    │      │ Secret  │      │
                    │   │replicas │      └─────────┘      │
                    │   └─────────┘                       │
                    │                                      │
                    │   NetworkPolicy: default-deny-all    │
                    └─────────────────────────────────────┘
```

## Prerequisites

- [minikube](https://minikube.sigs.k8s.io/docs/start/)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- [Docker Desktop](https://www.docker.com/products/docker-desktop/)

## Quick Start

```bash
# Clone the repo
git clone https://github.com/YOUR-USERNAME/k8s-platform-demo.git
cd k8s-platform-demo

# Deploy everything with one script
chmod +x scripts/deploy.sh
./scripts/deploy.sh
```

The script will:
1. Start minikube (if not running)
2. Enable the metrics-server addon (required for HPA)
3. Build the Docker image inside minikube's registry
4. Apply all Kubernetes manifests in the correct order
5. Wait for the deployment to become healthy

## Accessing the App

```bash
# Forward local port 8080 to the service
kubectl port-forward svc/platform-demo-service 8080:80 -n platform-demo
```

Then open your browser or use curl:

```bash
# Root endpoint — shows version, environment, and which pod handled the request
curl http://localhost:8080/

# Health probes
curl http://localhost:8080/health/live
curl http://localhost:8080/health/ready

# Sample API endpoints
curl http://localhost:8080/api/items
curl http://localhost:8080/api/items/1

# Config inspection (shows ConfigMap injection, Secret key is hidden)
curl http://localhost:8080/api/env
```

## Step-by-Step Walkthrough

### 1. View the running pods

```bash
kubectl get pods -n platform-demo
```

Notice there are 3 replicas. Hit the `/` endpoint multiple times — the `pod` field in the response will rotate, showing the Service load-balancing across all three.

### 2. Watch a rolling deployment

```bash
# Update the image tag to trigger a rolling update
kubectl set image deployment/platform-demo \
  platform-demo=k8s-platform-demo:1.0.0 \
  -n platform-demo

# Watch pods cycle in and out — zero downtime
kubectl rollout status deployment/platform-demo -n platform-demo
```

### 3. Observe the HPA

```bash
# Watch autoscaler in real time
kubectl get hpa -n platform-demo -w

# In a separate terminal, generate load to trigger scaling
kubectl run load-test --image=busybox --rm -it -n platform-demo -- \
  /bin/sh -c "while true; do wget -q -O- http://platform-demo-service/api/items; done"
```

### 4. Inspect ConfigMap and Secret injection

```bash
# See the ConfigMap values
kubectl describe configmap platform-demo-config -n platform-demo

# Confirm Secret exists (values are base64-encoded, not shown)
kubectl get secret platform-demo-secret -n platform-demo

# Verify they're injected into the running pod
kubectl exec -it deploy/platform-demo -n platform-demo -- env | grep APP_
```

### 5. Test network policy enforcement

```bash
# This should FAIL — default-deny blocks arbitrary pod-to-pod traffic
kubectl run test-pod --image=busybox --rm -it -n default -- \
  wget -qO- --timeout=5 http://platform-demo-service.platform-demo.svc.cluster.local

# Traffic within the namespace to the correct port should succeed
kubectl run test-pod --image=busybox --rm -it -n platform-demo -- \
  wget -qO- http://platform-demo-service/health/live
```

### 6. Verify RBAC

```bash
# The service account can read configmaps (allowed by Role)
kubectl auth can-i get configmaps \
  --as=system:serviceaccount:platform-demo:platform-demo-sa \
  -n platform-demo
# → yes

# But cannot delete pods (not in Role)
kubectl auth can-i delete pods \
  --as=system:serviceaccount:platform-demo:platform-demo-sa \
  -n platform-demo
# → no
```

## Project Structure

```
k8s-platform-demo/
├── app/
│   ├── app.py              # Flask application
│   ├── requirements.txt    # Python dependencies
│   └── Dockerfile          # Multi-stage, non-root image
├── k8s/
│   └── base/
│       ├── namespace.yaml      # Namespace isolation
│       ├── configmap.yaml      # Non-sensitive config
│       ├── secret.yaml         # Sensitive config
│       ├── rbac.yaml           # ServiceAccount + Role + RoleBinding
│       ├── deployment.yaml     # Workload with probes, security context, affinity
│       ├── service.yaml        # ClusterIP service
│       ├── hpa.yaml            # Horizontal Pod Autoscaler
│       └── networkpolicy.yaml  # Zero-trust network segmentation
├── scripts/
│   ├── deploy.sh           # One-command deployment
│   └── teardown.sh         # Clean removal
└── .github/
    └── workflows/
        └── ci.yaml         # GitHub Actions CI pipeline
```

## Teardown

```bash
./scripts/teardown.sh
```

## Key Design Decisions

**Why non-root containers?** Running as root inside a container is a common attack vector. If an attacker escapes the container, they'd have root on the node. Using a non-root user limits blast radius.

**Why default-deny NetworkPolicy?** Zero-trust networking — pods can't communicate with each other unless explicitly allowed. This limits lateral movement if one pod is compromised.

**Why separate ConfigMap and Secret?** ConfigMaps are for non-sensitive config (env names, hostnames). Secrets are for credentials. Keeping them separate allows different RBAC permissions and audit trails.

**Why HPA with both CPU and memory metrics?** CPU alone doesn't capture memory-bound workloads. Using both metrics gives the autoscaler a more complete picture of actual resource pressure.

## Related Projects

- [api-ecs-project](https://github.com/Dpalm88/api-ecs-project) — same Flask API pattern deployed on AWS ECS with Terraform

---

*Built as part of CKA (Certified Kubernetes Administrator) exam preparation and cloud/SRE portfolio development.*
