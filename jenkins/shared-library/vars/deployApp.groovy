#!/usr/bin/env groovy
// ============================================
// SHARED LIBRARY: deployApp
// ============================================
// Ham dung chung cho tat ca project khi deploy len K8s.
// Cac project khac chi can goi: deployApp(config)
//
// Su dung trong Jenkinsfile:
// @Library('devops-shared-lib') _
// deployApp(
//     environment: 'beta',
//     namespace: 'my-app-beta',
//     helmChart: './helm/my-app',
//     helmRelease: 'my-app',
//     valuesFile: 'helm/env-values/beta.yaml',
//     kubeconfigCredId: 'kubeconfig-beta',
//     registry: 'registry.example.com',
//     imageName: 'my-app',
//     imageTag: env.GIT_SHORT_COMMIT
// )

def call(Map config) {
    // Validate required params
    def required = ['environment', 'namespace', 'helmChart', 'helmRelease',
                     'valuesFile', 'kubeconfigCredId', 'registry', 'imageName', 'imageTag']
    required.each { param ->
        if (!config[param]) {
            error "Missing required parameter: ${param}"
        }
    }

    def fullImage = "${config.registry}/${config.imageName}:${config.imageTag}"

    echo """
    ╔══════════════════════════════════════╗
    ║  DEPLOYING TO: ${config.environment.toUpperCase().padRight(20)}║
    ║  Namespace:    ${config.namespace.padRight(20)}║
    ║  Image:        ${config.imageTag.padRight(20)}║
    ╚══════════════════════════════════════╝
    """

    withCredentials([file(credentialsId: config.kubeconfigCredId, variable: 'KUBECONFIG')]) {
        // Tao namespace neu chua co
        sh """
            kubectl create namespace ${config.namespace} \
                --dry-run=client -o yaml | kubectl apply -f -
        """

        // Deploy bang Helm
        sh """
            helm upgrade --install ${config.helmRelease} ${config.helmChart} \
                --namespace ${config.namespace} \
                --values ${config.valuesFile} \
                --set image.repository=${config.registry}/${config.imageName} \
                --set image.tag=${config.imageTag} \
                --set env.APP_VERSION=${config.imageTag} \
                --wait \
                --timeout ${config.timeout ?: '300s'} \
                --atomic \
                --history-max 10
        """

        // Verify rollout
        sh """
            kubectl rollout status deployment/${config.helmRelease} \
                -n ${config.namespace} \
                --timeout=${config.timeout ?: '300s'}
        """

        // Lay info pods moi
        sh "kubectl get pods -n ${config.namespace} -l app.kubernetes.io/name=${config.helmRelease}"
    }

    echo "Deploy to ${config.environment} COMPLETED!"
}
