#!/usr/bin/env groovy
// ============================================
// SHARED LIBRARY: smokeTest
// ============================================
// Chay basic health check sau khi deploy.
//
// Su dung:
// smokeTest(url: 'https://beta.demo-app.internal')

def call(Map config) {
    def url = config.url
    def healthPath = config.healthPath ?: '/healthz'
    def maxRetries = config.maxRetries ?: 5
    def waitSeconds = config.waitSeconds ?: 10

    echo "Running smoke test on ${url}${healthPath} (max ${maxRetries} retries)..."

    for (int i = 1; i <= maxRetries; i++) {
        def httpCode = sh(
            script: "curl -s -o /dev/null -w '%{http_code}' '${url}${healthPath}' || echo '000'",
            returnStdout: true
        ).trim()

        if (httpCode == '200') {
            echo "Smoke test PASSED (attempt ${i}/${maxRetries})"
            return true
        }

        echo "Attempt ${i}/${maxRetries} failed (HTTP ${httpCode})"

        if (i < maxRetries) {
            echo "Waiting ${waitSeconds}s before retry..."
            sleep(waitSeconds)
        }
    }

    error "Smoke test FAILED after ${maxRetries} attempts on ${url}${healthPath}"
}
