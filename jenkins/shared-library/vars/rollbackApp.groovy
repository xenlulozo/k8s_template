#!/usr/bin/env groovy
// ============================================
// SHARED LIBRARY: rollbackApp
// ============================================
// Rollback Helm release ve version truoc.
//
// Su dung:
// rollbackApp(
//     helmRelease: 'demo-app',
//     namespace: 'demo-app-prod',
//     kubeconfigCredId: 'kubeconfig-prod',
//     revision: 0    // 0 = version truoc do
// )

def call(Map config) {
    def release = config.helmRelease ?: 'demo-app'
    def namespace = config.namespace
    def revision = config.revision ?: 0

    echo """
    ╔══════════════════════════════════════╗
    ║  ⚠ ROLLING BACK: ${namespace.padRight(18)}║
    ║  Release:  ${release.padRight(25)}║
    ║  Revision: ${String.valueOf(revision).padRight(25)}║
    ╚══════════════════════════════════════╝
    """

    withCredentials([file(credentialsId: config.kubeconfigCredId, variable: 'KUBECONFIG')]) {
        // Xem history truoc khi rollback
        sh "helm history ${release} -n ${namespace} --max 5"

        // Rollback
        sh "helm rollback ${release} ${revision} -n ${namespace} --wait --timeout 300s"

        // Verify
        sh """
            kubectl rollout status deployment/${release} \
                -n ${namespace} \
                --timeout=300s
        """

        // Show pods sau rollback
        sh "kubectl get pods -n ${namespace}"
    }

    echo "Rollback ${namespace} COMPLETED!"
}
