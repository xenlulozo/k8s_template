#!/bin/sh
# ============================================
# ENTRYPOINT: Replace build-time placeholders voi runtime env
# ============================================
# Script nay chay MOI LAN container start.
# No tim tat ca placeholder trong JS files va thay bang
# gia tri that tu environment variables (K8s ConfigMap).
#
# Luu y: Chi replace NEXT_PUBLIC_* (client-side).
# Server-side env (DB_HOST, etc.) tu dong co tu K8s ConfigMap.

set -e

echo "=== Injecting runtime environment variables ==="

# Danh sach cac NEXT_PUBLIC env can replace
# Them vao day khi co env moi
ENV_VARS="
NEXT_PUBLIC_API_URL
NEXT_PUBLIC_GA_ID
NEXT_PUBLIC_SENTRY_DSN
NEXT_PUBLIC_APP_ENV
"

# Tim tat ca JS files trong .next/
JS_FILES=$(find /app/.next -name "*.js" -type f 2>/dev/null)

for VAR_NAME in $ENV_VARS; do
    # Lay gia tri hien tai cua env var
    VAR_VALUE=$(eval echo "\$$VAR_NAME")

    if [ -n "$VAR_VALUE" ]; then
        PLACEHOLDER="__BAKED_${VAR_NAME}__"

        echo "  Replacing ${PLACEHOLDER} → ${VAR_VALUE}"

        # Replace trong tat ca JS files
        for file in $JS_FILES; do
            sed -i "s|${PLACEHOLDER}|${VAR_VALUE}|g" "$file"
        done
    else
        echo "  WARNING: ${VAR_NAME} is not set, keeping placeholder"
    fi
done

echo "=== Environment injection complete ==="
echo ""

# Chay Next.js server
exec node server.js
