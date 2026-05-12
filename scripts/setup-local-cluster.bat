@echo off
chcp 65001 >nul
:: ============================================
:: SETUP LOCAL K8s CLUSTER + JENKINS (Windows)
:: ============================================
:: CHAY: scripts\setup-local-cluster.bat
:: YEU CAU: Docker Desktop, minikube, kubectl, helm

echo.
echo ======================================
echo   K8s + Jenkins Local Setup
echo ======================================
echo.

:: ===== KIEM TRA TOOLS =====
echo [0/6] Kiem tra tools...
where minikube >nul 2>nul
if %ERRORLEVEL% neq 0 (
    echo ERROR: minikube chua cai. Chay: choco install minikube
    goto :error
)
where kubectl >nul 2>nul
if %ERRORLEVEL% neq 0 (
    echo ERROR: kubectl chua cai. Chay: choco install kubernetes-cli
    goto :error
)
where helm >nul 2>nul
if %ERRORLEVEL% neq 0 (
    echo ERROR: helm chua cai. Chay: choco install kubernetes-helm
    goto :error
)
echo OK: minikube, kubectl, helm da san sang.
echo.

:: ===== BUOC 1: Khoi dong Minikube =====
echo [1/6] Khoi dong Minikube...
minikube status >nul 2>nul
if %ERRORLEVEL% equ 0 goto :minikube_running

echo Dang khoi dong (mat 3-5 phut, can Docker Desktop)...
minikube start --cpus=4 --memory=4096 --disk-size=30g --driver=docker --kubernetes-version=v1.28.0
if %ERRORLEVEL% neq 0 (
    echo ERROR: Khong the khoi dong Minikube!
    echo Dam bao Docker Desktop dang CHAY.
    goto :error
)
goto :minikube_done

:minikube_running
echo Minikube da chay san.

:minikube_done
echo.

:: ===== BUOC 2: Enable addons =====
echo [2/6] Enable addons...
minikube addons enable ingress
minikube addons enable metrics-server
minikube addons enable storage-provisioner
echo.

:: ===== BUOC 3: Tao namespaces =====
echo [3/6] Tao namespaces...
kubectl create namespace jenkins --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace demo-app-beta --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace demo-app-staging --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace demo-app-prod --dry-run=client -o yaml | kubectl apply -f -
echo.

:: ===== BUOC 4: Cai Jenkins =====
echo [4/6] Cai dat Jenkins (mat 3-5 phut)...
helm repo add jenkins https://charts.jenkins.io 2>nul
helm repo update >nul 2>nul

set "SCRIPT_DIR=%~dp0"
helm upgrade --install jenkins jenkins/jenkins --namespace jenkins --values "%SCRIPT_DIR%jenkins-helm-values.yaml" --wait --timeout 600s
if %ERRORLEVEL% neq 0 (
    echo ERROR: Cai Jenkins that bai!
    echo Kiem tra: kubectl get events -n jenkins
    goto :error
)
echo Jenkins installed OK.
echo.

:: ===== BUOC 5: Cho Jenkins ready =====
echo [5/6] Cho Jenkins khoi dong...
kubectl rollout status deployment/jenkins -n jenkins --timeout=300s
echo.

:: ===== BUOC 6: Ket qua =====
echo [6/6] HOAN TAT!
echo.
echo ================================================
echo.
echo   JENKINS DA SAN SANG!
echo.
echo   Buoc 1: Chay lenh nay (giu terminal mo):
echo     kubectl port-forward svc/jenkins 8080:8080 -n jenkins
echo.
echo   Buoc 2: Mo browser:
echo     http://localhost:8080
echo.
echo   Buoc 3: Dang nhap:
echo     Username: admin
echo     Password: admin123
echo.
echo   Namespaces da tao:
echo     jenkins            - Jenkins master
echo     demo-app-beta      - Beta env
echo     demo-app-staging   - Staging env
echo     demo-app-prod      - Production env
echo.
echo ================================================
echo.
goto :done

:error
echo.
echo Script THAT BAI. Kiem tra loi phia tren.
echo.

:done
pause
