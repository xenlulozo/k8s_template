# Next.js Environment Variables trong K8s

## Van de

Next.js (va React/Vue/Angular) co 2 loai env:
- **Build-time** (`NEXT_PUBLIC_*`): nhung vao JS bundle luc build, KHONG the thay doi luc runtime
- **Runtime** (server-side): doc duoc tu K8s ConfigMap/Secret binh thuong

## 3 Giai phap

### Cach 1: Build rieng moi env (don gian)
### Cach 2: Runtime env injection (kho hon, linh hoat hon)
### Cach 3: Hybrid (recommended cho production)

Xem chi tiet trong Jenkinsfile va Dockerfile mau.
