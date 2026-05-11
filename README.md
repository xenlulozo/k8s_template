# Kubernetes DevOps Template

Template production-ready cho Kubernetes voi Jenkins CI/CD.
Bao gom day du cac thanh phan can thiet de deploy ung dung len K8s voi 3 moi truong: **Beta → Staging → Production**.

---

## Cau truc thu muc

```
devops_template/
├── Jenkinsfile                    # Pipeline CI/CD chinh (DOC FILE NAY TRUOC!)
│
├── app/                           # Sample Application
│   ├── server.js                  # Node.js Express + Prometheus metrics
│   ├── Dockerfile                 # Multi-stage build, non-root user
│   ├── package.json
│   └── .dockerignore
│
├── k8s/                           # Kubernetes Manifests (Kustomize)
│   ├── base/                      # Base configs (dung chung)
│   │   ├── kustomization.yaml
│   │   ├── namespace.yaml         # Namespace
│   │   ├── configmap.yaml         # ConfigMap
│   │   ├── secret.yaml            # Secret
│   │   ├── deployment.yaml        # Deployment (QUAN TRONG NHAT)
│   │   ├── service.yaml           # Service (ClusterIP + NodePort)
│   │   ├── ingress.yaml           # Ingress (HTTP routing, SSL)
│   │   ├── hpa.yaml               # HPA (auto-scaling)
│   │   ├── pdb.yaml               # PDB (disruption budget)
│   │   ├── networkpolicy.yaml     # Network Policy (firewall)
│   │   └── rbac.yaml              # RBAC + ResourceQuota + LimitRange
│   └── overlays/                  # Environment-specific
│       ├── beta/                  # Beta (1 replica, debug)
│       ├── staging/               # Staging (2 replicas, info log)
│       └── prod/                  # Production (3+ replicas, full security)
│
├── helm/                          # Helm Chart
│   ├── demo-app/
│   │   ├── Chart.yaml
│   │   ├── values.yaml            # Default values
│   │   └── templates/
│   └── env-values/                # Helm values per environment
│       ├── beta.yaml              # Beta overrides
│       ├── staging.yaml           # Staging overrides
│       └── prod.yaml              # Production overrides
│
├── jenkins/                       # Jenkins Configuration
│   ├── k8s/                       # Jenkins chay trong K8s
│   │   ├── namespace.yaml
│   │   ├── deployment.yaml        # Jenkins master + PVC + Service + Ingress
│   │   ├── rbac.yaml              # RBAC: quyen deploy vao tung namespace
│   │   └── casc-config.yaml       # Configuration as Code (CasC)
│   └── shared-library/            # Jenkins Shared Library
│       └── vars/
│           ├── deployApp.groovy   # Ham deploy chung cho moi project
│           ├── rollbackApp.groovy # Ham rollback
│           ├── smokeTest.groovy   # Ham smoke test
│           └── notifySlack.groovy # Ham gui Slack
│
├── monitoring/                    # Monitoring Stack
│   ├── prometheus/
│   │   ├── prometheus-config.yaml
│   │   ├── alert-rules.yaml
│   │   └── servicemonitor.yaml
│   └── grafana/
│       └── dashboard.json
│
└── .github/workflows/
    └── ci-cd.yaml                 # GitHub Actions (backup/alternative)
```

---

## 3 Moi truong: Beta → Staging → Production

### Bang so sanh chi tiet

| | **BETA** | **STAGING** | **PRODUCTION** |
|--|----------|-------------|----------------|
| **Muc dich** | Dev/QA tu test | UAT, PM verify | User that dung |
| **Trigger** | Push `develop` | Push `main` | Manual approve |
| **Replicas** | 1 | 2 | 3+ (auto-scale) |
| **HPA** | Tat | 2-5 pods | 3-20 pods |
| **PDB** | Tat | minAvailable: 1 | minAvailable: 2 |
| **CPU request** | 50m | 100m | 200m |
| **CPU limit** | 200m | 500m | 1000m |
| **Memory request** | 64Mi | 128Mi | 256Mi |
| **Memory limit** | 128Mi | 256Mi | 512Mi |
| **Log level** | debug | info | warn |
| **SSL** | Khong | Internal cert | Let's Encrypt |
| **Domain** | beta.app.internal | staging.app.internal | app.example.com |
| **Network Policy** | Lax | Enabled | Strict |
| **Rollback** | Tu dong | Tu dong | Tu dong (neu fail) |
| **DB** | DB rieng (dummy data) | DB rieng (copy prod) | DB chinh |
| **Service type** | NodePort | ClusterIP | ClusterIP |

### Flow deploy

```
Developer push code
       │
       ▼
┌─────────────┐     ┌──────────┐     ┌──────────────┐
│ feature/*   │     │ develop  │     │    main      │
│ (CI only)   │     │          │     │              │
│ Test + Build│     │ Test     │     │ Test         │
└─────────────┘     │ Build    │     │ Build        │
                    │ Push     │     │ Push         │
                    │ Scan     │     │ Scan         │
                    │    │     │     │    │         │
                    │    ▼     │     │    ▼         │
                    │ ┌──────┐ │     │ ┌──────┐     │
                    │ │ BETA │ │     │ │ BETA │     │
                    │ │(auto)│ │     │ │(auto)│     │
                    │ └──────┘ │     │ └──┬───┘     │
                    └──────────┘     │    ▼         │
                                     │ ┌─────────┐  │
                                     │ │ STAGING │  │
                                     │ │ (auto)  │  │
                                     │ └──┬──────┘  │
                                     │    ▼         │
                                     │ ┌─────────┐  │
                                     │ │APPROVE? │  │
                                     │ └──┬──────┘  │
                                     │    ▼         │
                                     │ ┌─────────┐  │
                                     │ │  PROD   │  │
                                     │ │(deploy) │  │
                                     │ └─────────┘  │
                                     └──────────────┘
```

---

## Jenkins trong K8s

### Kien truc

```
┌─────────────────────────────────────────────────────┐
│ K8s Cluster                                         │
│                                                     │
│  ┌──────────────────┐  Namespace: jenkins            │
│  │ Jenkins Master   │                                │
│  │ (Pod + PVC)      │──┐                             │
│  │ - Pipeline       │  │  Tu dong tao Pod agents     │
│  │ - UI / CasC      │  │  khi co build moi           │
│  └──────────────────┘  │                             │
│                        │                             │
│  ┌─────────────────┐   │  ┌─────────────────┐        │
│  │ Agent: nodejs   │◀──┤  │ Agent: docker   │◀──┐    │
│  │ (test + build)  │   │  │ (build image)   │   │    │
│  └─────────────────┘   │  └─────────────────┘   │    │
│                        │                        │    │
│  ┌─────────────────┐   │                        │    │
│  │ Agent: k8s-deploy│◀─┘  Tu dong xoa khi xong!│    │
│  │ (helm + kubectl)│                            │    │
│  └────────┬────────┘                            │    │
│           │                                     │    │
│  ┌────────▼────────────────────────────────┐    │    │
│  │ demo-app-beta    │ demo-app-staging │ demo-app-prod │
│  │ (Namespace)      │ (Namespace)      │ (Namespace)   │
│  └─────────────────────────────────────────────────┘  │
└───────────────────────────────────────────────────────┘
```

### Dynamic Agents - Tai sao?

O cac cong ty truyen thong, Jenkins agents la **VM co dinh** (luon chay, ton tien).
Trong K8s, agents la **Pods tu dong**:
- Khi co build → K8s tao Pod agent → chay build → xong thi xoa Pod
- Khong ton tai nguyen khi khong co build
- Scale duoc (nhieu builds = nhieu Pods dong thoi)
- Moi build co moi truong sach (khong bi anh huong boi build truoc)

### Cai Jenkins len K8s

```bash
# Cach 1: Helm (recommended)
helm repo add jenkins https://charts.jenkins.io
helm install jenkins jenkins/jenkins \
  -n jenkins --create-namespace \
  -f jenkins/k8s/jenkins-helm-values.yaml

# Cach 2: Manifests thu cong
kubectl apply -f jenkins/k8s/namespace.yaml
kubectl apply -f jenkins/k8s/rbac.yaml
kubectl apply -f jenkins/k8s/casc-config.yaml
kubectl apply -f jenkins/k8s/deployment.yaml

# Lay mat khau admin
kubectl exec -it svc/jenkins -n jenkins -- cat /var/jenkins_home/secrets/initialAdminPassword

# Truy cap Jenkins UI
kubectl port-forward svc/jenkins 8080:8080 -n jenkins
# -> http://localhost:8080/jenkins
```

### Plugins Jenkins can cai

| Plugin | Muc dich |
|--------|----------|
| **kubernetes** | Dynamic Pod agents |
| **configuration-as-code** | CasC (YAML config) |
| **pipeline** | Declarative Pipeline |
| **git** | Git SCM |
| **docker-workflow** | Docker build trong pipeline |
| **credentials-binding** | Inject secrets vao pipeline |
| **role-strategy** | RBAC cho Jenkins users |
| **slack** | Thong bao Slack |
| **blueocean** | UI dep hon |

---

## Kien thuc K8s can nam

### 1. Cac Resource co ban

| Resource | Muc dich | Vi du |
|----------|----------|-------|
| **Pod** | Don vi nho nhat, chua 1+ container | Khong tao truc tiep, dung Deployment |
| **Deployment** | Quan ly Pod replicas, rolling update | Deploy app |
| **Service** | Stable endpoint cho nhom Pods | ClusterIP, NodePort, LoadBalancer |
| **ConfigMap** | Luu config khong bi mat | APP_ENV, LOG_LEVEL |
| **Secret** | Luu du lieu nhay cam | DB password, API key |
| **Namespace** | Phan tach tai nguyen | beta, staging, prod |

### 2. Cac Resource nang cao

| Resource | Muc dich | Khi nao dung |
|----------|----------|-------------|
| **Ingress** | HTTP routing + SSL | Expose app ra internet |
| **HPA** | Auto-scale Pods | Khi traffic khong du doan |
| **PDB** | Dam bao availability | Khi can zero-downtime maintenance |
| **NetworkPolicy** | Firewall cho Pods | Bao mat production |
| **RBAC** | Phan quyen | Nhieu team dung chung cluster |
| **ResourceQuota** | Gioi han tai nguyen | Tranh 1 team dung het resources |

### 3. He thong phan cap

```
Deployment
  └── ReplicaSet (tu dong tao)
       └── Pod
            └── Container
                 └── Image (Docker)
```

### 4. Probes (Health Checks)

```
Startup Probe:    "App da start xong chua?"  -> Fail = restart
Liveness Probe:   "App con song khong?"      -> Fail = restart
Readiness Probe:  "App san sang nhan traffic?" -> Fail = ngung gui traffic
```

---

## Huong dan su dung

### Buoc 1: Cai dat tools

```bash
# kubectl - CLI chinh cua K8s
# Helm - Package manager cho K8s
# Minikube - K8s local (hoc tap)

# Mac:
brew install kubectl helm minikube

# Windows (choco):
choco install kubernetes-cli kubernetes-helm minikube

# Linux:
# Xem docs cua tung tool
```

### Buoc 2: Tao K8s cluster (local)

```bash
minikube start --cpus=4 --memory=4096 --driver=docker
kubectl cluster-info
kubectl get nodes
```

### Buoc 3: Build Docker image

```bash
eval $(minikube docker-env)
docker build -t demo-app:1.0.0 ./app/
```

### Buoc 4A: Deploy bang Kustomize (thu cong)

```bash
# Deploy beta
kubectl apply -k k8s/overlays/beta
kubectl get all -n demo-app-beta

# Deploy staging
kubectl apply -k k8s/overlays/staging

# Deploy production
kubectl apply -k k8s/overlays/prod
```

### Buoc 4B: Deploy bang Helm (thu cong)

```bash
# Deploy beta
helm install demo-app ./helm/demo-app \
  -n demo-app-beta --create-namespace \
  -f helm/env-values/beta.yaml

# Deploy staging
helm install demo-app ./helm/demo-app \
  -n demo-app-staging --create-namespace \
  -f helm/env-values/staging.yaml

# Deploy prod
helm install demo-app ./helm/demo-app \
  -n demo-app-prod --create-namespace \
  -f helm/env-values/prod.yaml

# Upgrade (thay doi version)
helm upgrade demo-app ./helm/demo-app \
  -n demo-app-prod -f helm/env-values/prod.yaml \
  --set image.tag=2.0.0

# Rollback
helm rollback demo-app 1 -n demo-app-prod
```

### Buoc 4C: Deploy bang Jenkins (recommended)

```bash
# 1. Push code len Git
# 2. Jenkins tu dong detect va chay pipeline
# 3. Pipeline: Test → Build → Push → Deploy (Beta → Staging → Prod)
# 4. Production can Manual Approve tren Jenkins UI
```

### Buoc 5: Truy cap ung dung

```bash
# Port forward
kubectl port-forward svc/beta-demo-app 8080:80 -n demo-app-beta

# NodePort (beta)
minikube service beta-demo-app-nodeport -n demo-app-beta

# Ingress
minikube addons enable ingress
# Them vao /etc/hosts: <minikube-ip> beta.demo-app.internal
```

---

## Cac lenh K8s thuong dung

```bash
# === XEM RESOURCES ===
kubectl get pods -n demo-app-beta                  # Xem pods
kubectl get all -n demo-app-beta                   # Xem tat ca
kubectl describe pod <pod-name> -n demo-app-beta   # Chi tiet pod

# === LOGS ===
kubectl logs <pod-name> -n demo-app-beta           # Xem logs
kubectl logs <pod-name> -f -n demo-app-beta        # Follow logs
kubectl logs -l app.kubernetes.io/name=demo-app -n demo-app-beta  # Logs theo label

# === DEBUG ===
kubectl exec -it <pod-name> -n demo-app-beta -- sh   # Shell vao container
kubectl top pods -n demo-app-beta                     # Xem CPU/Memory
kubectl get events -n demo-app-beta --sort-by='.lastTimestamp'

# === DEPLOYMENT ===
kubectl rollout status deployment/demo-app -n demo-app-prod
kubectl rollout history deployment/demo-app -n demo-app-prod
kubectl rollout undo deployment/demo-app -n demo-app-prod    # Rollback!
kubectl scale deployment/demo-app --replicas=5 -n demo-app-prod

# === HELM ===
helm list -A                                          # Xem tat ca releases
helm history demo-app -n demo-app-prod                # Lich su deploy
helm rollback demo-app 1 -n demo-app-prod             # Rollback
helm diff upgrade demo-app ./helm/demo-app -n demo-app-prod  # Preview changes

# === CONTEXT ===
kubectl config get-contexts
kubectl config use-context <name>
kubectl config set-context --current --namespace=demo-app-beta
```

---

## Best Practices (de mang di phong van)

### Kubernetes
1. **Luon set resource requests/limits** - Tranh 1 Pod chiem het tai nguyen
2. **Dung health probes** - K8s tu restart/remove Pod loi
3. **KHONG dung :latest tag** - Khong biet dang chay version nao
4. **Non-root container** - Bao mat co ban
5. **Dung Namespace** - Tach biet environments va teams
6. **RBAC least privilege** - Chi cap dung quyen can thiet
7. **NetworkPolicy** - Khong cho phep moi Pod noi chuyen voi nhau
8. **HPA + PDB** - Auto-scale + zero-downtime maintenance
9. **GitOps** - Moi thay doi qua Git, khong kubectl apply truc tiep tren prod
10. **Monitoring & Alerting** - Biet van de TRUOC khi user bao

### Jenkins + K8s
1. **Dynamic agents** - Khong dung fixed VM, dung K8s Pod agents
2. **Pipeline as Code** - Jenkinsfile nam trong repo, version control
3. **Shared Library** - Dung chung logic deploy cho nhieu project
4. **CasC** - Cau hinh Jenkins bang YAML, khong click UI
5. **Credentials** - Secrets luu trong Jenkins/K8s, KHONG hardcode trong Jenkinsfile
6. **Manual approve cho prod** - BAT BUOC co nguoi review truoc khi len prod
7. **Auto rollback** - Neu health check fail sau deploy prod → tu dong rollback
8. **Tach RBAC theo env** - Jenkins chi co quyen deploy vao namespace tuong ung

### Multi-Environment
1. **Moi env co namespace rieng** - Tach biet hoan toan
2. **Moi env co DB rieng** - KHONG BAO GIO dung chung DB
3. **Config khac nhau** - Dung Helm values hoac Kustomize overlays
4. **Beta → Staging → Prod** - Khong duoc skip step
5. **Prod giong Staging** - Staging phai mirror production nhat co the

---

## Helm vs Kustomize

| | **Helm** | **Kustomize** |
|--|----------|---------------|
| Kieu | Template engine | Overlay/patch |
| Hoc | Kho hon (Go templates) | De hon (chi YAML) |
| Ecosystem | Rat lon (charts san) | Nho hon |
| Rollback | Co (helm rollback) | Khong (dung Git) |
| Dung khi | App phuc tap, nhieu config | App don gian, multi-env |

**Goi y**: Template nay cung cap CA HAI. Dung Helm khi deploy qua Jenkins (co rollback).
Dung Kustomize khi can deploy nhanh bang kubectl.
