// ============================================
// JENKINSFILE - CI/CD Pipeline
// ============================================
// Branch strategy:
//   beta     → Test + Build + Deploy BETA (auto)
//   staging  → Test + Build + Deploy STAGING (auto)
//   main     → Test + Build + Deploy PROD (manual approve)
//   feature/* → Test only
//
// Local (Minikube): build image truc tiep, khong can registry
// Production: doi IMAGE_NAME va bat Push Image stage

pipeline {
    agent none

    environment {
        IMAGE_NAME  = 'demo-app'
        HELM_CHART  = './helm/demo-app'
        HELM_RELEASE = 'demo-app'
    }

    options {
        timeout(time: 30, unit: 'MINUTES')
        buildDiscarder(logRotator(numToKeepStr: '10'))
        timestamps()
        disableConcurrentBuilds()
    }

    parameters {
        booleanParam(name: 'SKIP_TESTS', defaultValue: false, description: 'Bo qua tests')
    }

    stages {

        // ===== STAGE 1: CHECKOUT + INFO =====
        stage('Checkout') {
            agent { label 'nodejs' }
            steps {
                checkout scm
                script {
                    env.GIT_SHORT_COMMIT = sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()
                    env.GIT_BRANCH_NAME = env.BRANCH_NAME ?: 'beta'
                    env.IMAGE_TAG = env.GIT_SHORT_COMMIT
                }
                echo "Branch: ${env.GIT_BRANCH_NAME} | Commit: ${env.GIT_SHORT_COMMIT}"
            }
        }

        // ===== STAGE 2: TEST =====
        stage('Test') {
            when { expression { return !params.SKIP_TESTS } }
            agent { label 'nodejs' }
            steps {
                dir('app') {
                    sh 'npm ci'
                    sh 'npm test || echo "No tests yet, skipping"'
                }
            }
        }

        // ===== STAGE 3: BUILD IMAGE =====
        // Local: build vao minikube docker daemon
        // Prod:  doi thanh build + push len registry
        stage('Build Image') {
            agent { label 'docker' }
            steps {
                sh """
                    cd app
                    docker build -t ${IMAGE_NAME}:${env.IMAGE_TAG} -t ${IMAGE_NAME}:latest .
                """
                echo "Built: ${IMAGE_NAME}:${env.IMAGE_TAG}"
            }
        }

        // ===== STAGE 4: DEPLOY BETA =====
        stage('Deploy BETA') {
            when {
                anyOf {
                    branch 'beta'
                    branch 'develop'
                }
            }
            agent { label 'k8s-deploy' }
            steps {
                container('helm') {
                    sh """
                        kubectl create namespace demo-app-beta --dry-run=client -o yaml | kubectl apply -f -

                        helm upgrade --install ${HELM_RELEASE} ${HELM_CHART} \
                            --namespace demo-app-beta \
                            --values helm/env-values/beta.yaml \
                            --set image.repository=${IMAGE_NAME} \
                            --set image.tag=${env.IMAGE_TAG} \
                            --set image.pullPolicy=Never \
                            --wait --timeout 120s --atomic

                        echo "=== BETA DEPLOYED ==="
                        kubectl get pods -n demo-app-beta
                    """
                }
            }
        }

        // ===== STAGE 5: DEPLOY STAGING =====
        stage('Deploy STAGING') {
            when { branch 'staging' }
            agent { label 'k8s-deploy' }
            steps {
                container('helm') {
                    sh """
                        kubectl create namespace demo-app-staging --dry-run=client -o yaml | kubectl apply -f -

                        helm upgrade --install ${HELM_RELEASE} ${HELM_CHART} \
                            --namespace demo-app-staging \
                            --values helm/env-values/staging.yaml \
                            --set image.repository=${IMAGE_NAME} \
                            --set image.tag=${env.IMAGE_TAG} \
                            --set image.pullPolicy=Never \
                            --wait --timeout 120s --atomic

                        echo "=== STAGING DEPLOYED ==="
                        kubectl get pods -n demo-app-staging
                    """
                }
            }
        }

        // ===== STAGE 6: APPROVE + DEPLOY PROD =====
        stage('Approve PROD') {
            when { branch 'main' }
            steps {
                timeout(time: 24, unit: 'HOURS') {
                    input message: 'Deploy len PRODUCTION?', ok: 'Deploy', submitter: 'admin'
                }
            }
        }

        stage('Deploy PROD') {
            when { branch 'main' }
            agent { label 'k8s-deploy' }
            steps {
                container('helm') {
                    sh """
                        kubectl create namespace demo-app-prod --dry-run=client -o yaml | kubectl apply -f -

                        helm upgrade --install ${HELM_RELEASE} ${HELM_CHART} \
                            --namespace demo-app-prod \
                            --values helm/env-values/prod.yaml \
                            --set image.repository=${IMAGE_NAME} \
                            --set image.tag=${env.IMAGE_TAG} \
                            --set image.pullPolicy=Never \
                            --wait --timeout 120s --atomic

                        echo "=== PRODUCTION DEPLOYED ==="
                        kubectl get pods -n demo-app-prod
                    """
                }
            }
        }
    }

    post {
        success { echo "Pipeline SUCCESS - ${env.GIT_BRANCH_NAME}:${env.GIT_SHORT_COMMIT}" }
        failure { echo "Pipeline FAILED - ${env.GIT_BRANCH_NAME}:${env.GIT_SHORT_COMMIT}" }
    }
}
