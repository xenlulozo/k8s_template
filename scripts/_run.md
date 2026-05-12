# Huong dan test CI/CD tu A-Z

## Flow tong quan

```
Git push (branch beta)
    → Webhook trigger Jenkins
    → Jenkins tao Pod agents tu dong
    → Checkout → Test → Build Image → Deploy BETA
    → Pod agents tu dong bi xoa
```

---

## Buoc 1: Dam bao Jenkins dang chay

```cmd
kubectl get pods -n jenkins
```

Can thay: `jenkins-0   2/2   Running`

Neu chua chay:
```cmd
scripts\setup-local-cluster.bat
```

---

## Buoc 2: Port-forward Jenkins (GIU TERMINAL NAY MO)

```cmd
kubectl port-forward svc/jenkins 8080:8080 -n jenkins
```

Mo browser: http://localhost:8080
- Username: `admin`
- Password: `admin123`

---

## Buoc 3: Push code len Git

```cmd
cd E:\DEV\Devops\devops_template

git init
git add .
git commit -m "init: K8s DevOps template"

:: Tao repo tren GitHub/GitLab truoc, roi:
git remote add origin https://github.com/<username>/devops-template.git
git push -u origin main

:: Tao branch beta
git checkout -b beta
git push -u origin beta
```

---

## Buoc 4: Tao Pipeline trong Jenkins

1. http://localhost:8080 → **New Item**
2. Ten: `demo-app`
3. Chon: **Multibranch Pipeline** → OK
4. **Branch Sources** → Add source → **Git**
   - Repository URL: `https://github.com/<username>/devops-template.git`
   - Credentials: them neu repo private (xem buoc 4b)
5. **Build Configuration**
   - Script Path: `Jenkinsfile`
6. **Scan Multibranch Pipeline Triggers**
   - Check **Periodically if not otherwise run** → 1 minute
7. **Save** → Jenkins tu scan va build

### Buoc 4b: Them Git credentials (repo private)

1. Manage Jenkins → Credentials → (global) → Add Credentials
2. Kind: **Username with password**
   - Username: GitHub username
   - Password: Personal Access Token (PAT)
   - ID: `git-credentials`

---

## Buoc 5: Setup Webhook (auto trigger khi push)

### Cach A: Dung ngrok (local)

```cmd
:: Terminal moi (giu mo)
ngrok http 8080
```

Lay URL: `https://xxxx.ngrok-free.app`

GitHub repo → Settings → Webhooks → Add webhook:
- URL: `https://xxxx.ngrok-free.app/multibranch-webhook-trigger/invoke?token=demo-app`
- Content type: `application/json`
- Events: Just the push event

### Cach B: Khong co ngrok (trigger thu cong)

Jenkins UI → demo-app → branch `beta` → **Build Now**

---

## Buoc 6: Test CICD

```cmd
git checkout beta

:: Sua gi do
echo // trigger cicd >> app\server.js

git add .
git commit -m "test: trigger pipeline"
git push origin beta
```

### Ket qua mong doi tren Jenkins UI:

```
✅ Checkout     (lay code tu git)
✅ Test         (npm ci + npm test)
✅ Build Image  (docker build)
✅ Deploy BETA  (helm install → demo-app-beta namespace)
```

### Kiem tra app chay chua:

```cmd
kubectl get pods -n demo-app-beta

:: Port forward (terminal moi)
kubectl port-forward svc/demo-app 9090:80 -n demo-app-beta

:: Mo browser: http://localhost:9090
:: Thay: {"app":"k8s-demo-app","environment":"beta",...}
```

---

## Buoc 7: Test staging + prod

```cmd
:: Tao branch staging tu beta
git checkout -b staging
git push -u origin staging
:: → Jenkins tu dong Deploy STAGING

:: Merge vao main cho production
git checkout main
git merge staging
git push origin main
:: → Jenkins DUNG LAI cho "Approve"
:: → Vao Jenkins UI click "Deploy" → deploy PROD
```

---

## Troubleshooting

| Van de | Lenh kiem tra |
|--------|---------------|
| Pipeline khong chay | Jenkins UI → demo-app → Scan Multibranch Pipeline Now |
| Agent Pod khong tao | `kubectl get pods -n jenkins -l jenkins/agent=true` |
| Deploy fail | `kubectl get events -n demo-app-beta --sort-by='.lastTimestamp'` |
| App loi | `kubectl logs -l app.kubernetes.io/name=demo-app -n demo-app-beta` |
| Jenkins loi | `kubectl logs jenkins-0 -n jenkins -c jenkins --tail=50` |
