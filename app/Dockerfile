# ============================================
# MULTI-STAGE BUILD - Best practice cho production
# ============================================

# Stage 1: Build dependencies
# Dùng alpine để image nhẹ hơn (~50MB thay vì ~900MB)
FROM node:20-alpine AS builder

WORKDIR /app

# Copy package files trước để tận dụng Docker layer caching
# Nếu package.json không đổi -> Docker sẽ dùng cache cho bước npm install
COPY package*.json ./
RUN npm ci --only=production

# Stage 2: Production image
FROM node:20-alpine AS production

# Thêm metadata cho image
LABEL maintainer="your-email@company.com"
LABEL description="K8s Demo Application"

# Security: Tạo user riêng, KHÔNG chạy container bằng root
RUN addgroup -g 1001 -S appgroup && \
    adduser -S appuser -u 1001 -G appgroup

WORKDIR /app

# Copy dependencies từ builder stage
COPY --from=builder /app/node_modules ./node_modules

# Copy source code
COPY . .

# Đổi ownership cho app user
RUN chown -R appuser:appgroup /app

# Chuyển sang non-root user
USER appuser

# Expose port (chỉ là documentation, không thực sự mở port)
EXPOSE 3000

# Health check trong Docker (bổ sung cho K8s probes)
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:3000/healthz || exit 1

# Chạy app
CMD ["node", "server.js"]
