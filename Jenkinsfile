// ============================================
// JENKINSFILE - Declarative Pipeline
// ============================================
// Pipeline CI/CD chinh cho ung dung.
// File nay nam o ROOT cua repo, Jenkins tu dong doc.
//
// FLOW:
// ┌──────┐   ┌───────┐   ┌──────────┐   ┌─────────┐   ┌──────────┐
// │Checkout├──▶│ Test  ├──▶│Build Image├──▶│Push Image├──▶│ Security │
// └──────┘   └───────┘   └──────────┘   └────┬────┘   └─────┬────┘
//                                             │              │
//                    ┌────────────────────────┘              │
//                    ▼                                       │
//              ┌──────────┐   ┌──────────────┐   ┌──────────▼───┐
//              │Deploy BETA├──▶│Deploy STAGING├──▶│Deploy PROD   │
//              │ (auto)   │   │ (auto)       │   │(MANUAL APPROVE)
//              └──────────┘   └──────────────┘   └──────────────┘
//
// Branch strategy:
// - feature/* → chi chay Test + Build (khong deploy)
// - develop   → Test + Build + Deploy BETA
// - main      → Test + Build + Deploy BETA + STAGING + PROD (approve)
// - tag v*    → Test + Build + Deploy PROD

pipeline {
    // Agent: su dung Kubernetes dynamic pods
    agent none

    // Bien moi truong dung chung
    environment {
        // Docker registry
        REGISTRY        = 'registry.example.com'
        IMAGE_NAME      = 'demo-app'
        IMAGE_TAG       = "${env.GIT_COMMIT?.take(8) ?: 'latest'}"
        FULL_IMAGE      = "${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}"

        // Helm chart
        HELM_CHART      = './helm/demo-app'
        HELM_RELEASE    = 'demo-app'

        // Git info
        GIT_REPO        = credentials('git-credentials')

        // Slack notification (optional)
        SLACK_CHANNEL   = '#deployments'
    }

    // Cau hinh pipeline
    options {
        // Timeout toan bo pipeline
        timeout(time: 60, unit: 'MINUTES')
        // Giu 10 builds gan nhat
        buildDiscarder(logRotator(numToKeepStr: '10'))
        // Hien thi timestamp trong log
        timestamps()
        // Khong cho chay 2 builds cung luc tren 1 branch
        disableConcurrentBuilds()
        // Retry toan bo pipeline neu fail
        // retry(1)
    }

    // Parameters: cho phep user chon khi trigger manual
    parameters {
        choice(
            name: 'DEPLOY_ENV',
            choices: ['auto', 'beta', 'staging', 'prod'],
            description: 'Chon environment de deploy (auto = theo branch strategy)'
        )
        booleanParam(
            name: 'SKIP_TESTS',
            defaultValue: false,
            description: 'Bo qua tests (CHI DUNG KHI KHAN CAP!)'
        )
        booleanParam(
            name: 'FORCE_DEPLOY',
            defaultValue: false,
            description: 'Force deploy khong can check (NGUY HIEM!)'
        )
    }

    stages {
        // ===== STAGE 1: CHECKOUT =====
        stage('Checkout') {
            agent { label 'nodejs' }
            steps {
                checkout scm
                script {
                    // Luu git info de dung o cac stage sau
                    env.GIT_SHORT_COMMIT = sh(
                        script: 'git rev-parse --short HEAD',
                        returnStdout: true
                    ).trim()
                    env.GIT_BRANCH_NAME = env.BRANCH_NAME ?: env.GIT_BRANCH
                    env.IMAGE_TAG = env.GIT_SHORT_COMMIT

                    echo "Branch: ${env.GIT_BRANCH_NAME}"
                    echo "Commit: ${env.GIT_SHORT_COMMIT}"
                    echo "Image:  ${env.FULL_IMAGE}"
                }
            }
        }

        // ===== STAGE 2: TEST =====
        stage('Test') {
            when {
                expression { return !params.SKIP_TESTS }
            }
            agent { label 'nodejs' }
            steps {
                dir('app') {
                    sh 'npm ci'
                    sh 'npm test'
                }
            }
            post {
                always {
                    // Publish test results
                    junit allowEmptyResults: true, testResults: 'app/test-results/*.xml'
                }
            }
        }

        // ===== STAGE 3: BUILD DOCKER IMAGE =====
        stage('Build Image') {
            agent { label 'docker' }
            steps {
                script {
                    echo "Building image: ${FULL_IMAGE}"
                    sh """
                        cd app
                        docker build \
                            --build-arg APP_VERSION=${IMAGE_TAG} \
                            -t ${FULL_IMAGE} \
                            -t ${REGISTRY}/${IMAGE_NAME}:${env.GIT_BRANCH_NAME} \
                            .
                    """
                }
            }
        }

        // ===== STAGE 4: PUSH IMAGE =====
        stage('Push Image') {
            agent { label 'docker' }
            when {
                anyOf {
                    branch 'develop'
                    branch 'main'
                    buildingTag()
                }
            }
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'docker-registry',
                        usernameVariable: 'DOCKER_USER',
                        passwordVariable: 'DOCKER_PASS'
                    )
                ]) {
                    sh """
                        echo "\${DOCKER_PASS}" | docker login ${REGISTRY} -u "\${DOCKER_USER}" --password-stdin
                        docker push ${FULL_IMAGE}
                        docker push ${REGISTRY}/${IMAGE_NAME}:${env.GIT_BRANCH_NAME}
                    """
                }
            }
        }

        // ===== STAGE 5: SECURITY SCAN =====
        stage('Security Scan') {
            agent { label 'docker' }
            when {
                anyOf {
                    branch 'develop'
                    branch 'main'
                }
            }
            steps {
                sh """
                    # Scan image voi Trivy
                    docker run --rm \
                        -v /var/run/docker.sock:/var/run/docker.sock \
                        aquasec/trivy image \
                        --severity HIGH,CRITICAL \
                        --exit-code 0 \
                        ${FULL_IMAGE}
                """
            }
            post {
                failure {
                    echo "WARNING: Security vulnerabilities found!"
                    // Khong fail build, chi canh bao
                    // Neu muon fail: doi exit-code 0 thanh 1
                }
            }
        }

        // ===== STAGE 6: DEPLOY BETA =====
        stage('Deploy BETA') {
            when {
                anyOf {
                    branch 'develop'
                    branch 'main'
                    expression { return params.DEPLOY_ENV == 'beta' }
                }
            }
            agent { label 'k8s-deploy' }
            environment {
                NAMESPACE = 'demo-app-beta'
                ENV_NAME  = 'beta'
            }
            steps {
                deployWithHelm(
                    environment: 'beta',
                    namespace: 'demo-app-beta',
                    valuesFile: 'helm/env-values/beta.yaml',
                    kubeconfigCredId: 'kubeconfig-beta'
                )
            }
            post {
                success {
                    echo "BETA deployed successfully! URL: https://beta.demo-app.internal"
                }
                failure {
                    echo "BETA deployment FAILED!"
                }
            }
        }

        // ===== STAGE 7: DEPLOY STAGING =====
        stage('Deploy STAGING') {
            when {
                anyOf {
                    branch 'main'
                    expression { return params.DEPLOY_ENV == 'staging' }
                }
            }
            agent { label 'k8s-deploy' }
            steps {
                deployWithHelm(
                    environment: 'staging',
                    namespace: 'demo-app-staging',
                    valuesFile: 'helm/env-values/staging.yaml',
                    kubeconfigCredId: 'kubeconfig-staging'
                )
            }
            post {
                success {
                    // Chay smoke test sau khi deploy staging
                    script {
                        runSmokeTest('https://staging.demo-app.internal')
                    }
                }
            }
        }

        // ===== STAGE 8: APPROVAL CHO PRODUCTION =====
        stage('Approve PROD') {
            when {
                anyOf {
                    branch 'main'
                    buildingTag()
                    expression { return params.DEPLOY_ENV == 'prod' }
                }
            }
            steps {
                // Cho nguoi co quyen approve tren Jenkins
                timeout(time: 24, unit: 'HOURS') {
                    input(
                        message: "Deploy ${IMAGE_TAG} len PRODUCTION?",
                        ok: 'Deploy to PROD',
                        submitter: 'admin,devops-team,tech-lead',
                        parameters: [
                            string(
                                name: 'APPROVE_REASON',
                                defaultValue: '',
                                description: 'Ly do deploy (bat buoc)'
                            )
                        ]
                    )
                }
            }
        }

        // ===== STAGE 9: DEPLOY PRODUCTION =====
        stage('Deploy PROD') {
            when {
                anyOf {
                    branch 'main'
                    buildingTag()
                    expression { return params.DEPLOY_ENV == 'prod' }
                }
            }
            agent { label 'k8s-deploy' }
            steps {
                deployWithHelm(
                    environment: 'prod',
                    namespace: 'demo-app-prod',
                    valuesFile: 'helm/env-values/prod.yaml',
                    kubeconfigCredId: 'kubeconfig-prod'
                )
            }
            post {
                success {
                    script {
                        runSmokeTest('https://demo-app.example.com')
                    }
                    echo "PRODUCTION deployed successfully!"
                }
                failure {
                    // Tu dong ROLLBACK neu deploy prod fail
                    script {
                        rollback(
                            namespace: 'demo-app-prod',
                            kubeconfigCredId: 'kubeconfig-prod'
                        )
                    }
                }
            }
        }
    }

    // ===== POST ACTIONS (chay sau khi pipeline ket thuc) =====
    post {
        success {
            echo "Pipeline completed successfully!"
            // Gui thong bao Slack/Teams
            // slackSend(
            //     channel: env.SLACK_CHANNEL,
            //     color: 'good',
            //     message: "SUCCESS: ${env.JOB_NAME} #${env.BUILD_NUMBER} - ${env.GIT_SHORT_COMMIT}"
            // )
        }
        failure {
            echo "Pipeline FAILED!"
            // slackSend(
            //     channel: env.SLACK_CHANNEL,
            //     color: 'danger',
            //     message: "FAILED: ${env.JOB_NAME} #${env.BUILD_NUMBER} - ${env.GIT_SHORT_COMMIT}"
            // )
        }
        always {
            // Clean workspace
            echo "Pipeline finished at ${new Date()}"
        }
    }
}

// ============================================
// SHARED FUNCTIONS
// ============================================

/**
 * Deploy ung dung bang Helm.
 * Ham nay duoc dung cho TAT CA environments, chi khac values file.
 */
def deployWithHelm(Map config) {
    withCredentials([file(credentialsId: config.kubeconfigCredId, variable: 'KUBECONFIG')]) {
        container('helm') {
            sh """
                echo "=== Deploying to ${config.environment} ==="
                echo "Namespace: ${config.namespace}"
                echo "Image: ${FULL_IMAGE}"

                # Tao namespace neu chua co
                kubectl create namespace ${config.namespace} --dry-run=client -o yaml | kubectl apply -f -

                # Deploy bang Helm
                helm upgrade --install ${HELM_RELEASE} ${HELM_CHART} \\
                    --namespace ${config.namespace} \\
                    --values ${config.valuesFile} \\
                    --set image.repository=${REGISTRY}/${IMAGE_NAME} \\
                    --set image.tag=${IMAGE_TAG} \\
                    --set env.APP_VERSION=${IMAGE_TAG} \\
                    --wait \\
                    --timeout 300s \\
                    --atomic

                # Verify
                kubectl rollout status deployment/${HELM_RELEASE} \\
                    -n ${config.namespace} \\
                    --timeout=300s

                echo "=== Deploy ${config.environment} DONE ==="
            """
        }
    }
}

/**
 * Chay smoke test sau deploy.
 * Neu fail -> pipeline fail -> trigger rollback (o prod).
 */
def runSmokeTest(String url) {
    container('kubectl') {
        sh """
            echo "Running smoke test on ${url}..."
            for i in 1 2 3 4 5; do
                HTTP_CODE=\$(curl -s -o /dev/null -w "%{http_code}" "${url}/healthz" || echo "000")
                if [ "\$HTTP_CODE" = "200" ]; then
                    echo "Smoke test PASSED (attempt \$i)"
                else
                    echo "Smoke test attempt \$i failed (HTTP \$HTTP_CODE)"
                    if [ \$i -eq 5 ]; then
                        echo "Smoke test FAILED after 5 attempts!"
                        exit 1
                    fi
                    sleep 10
                fi
            done
        """
    }
}

/**
 * Rollback deployment ve version truoc.
 * QUAN TRONG: Chi dung cho production!
 */
def rollback(Map config) {
    withCredentials([file(credentialsId: config.kubeconfigCredId, variable: 'KUBECONFIG')]) {
        container('helm') {
            sh """
                echo "=== ROLLING BACK ${config.namespace} ==="
                helm rollback ${HELM_RELEASE} 0 -n ${config.namespace}
                kubectl rollout status deployment/${HELM_RELEASE} \\
                    -n ${config.namespace} \\
                    --timeout=300s
                echo "=== ROLLBACK DONE ==="
            """
        }
    }
}
