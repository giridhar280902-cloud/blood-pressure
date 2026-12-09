pipeline {
    agent any
    tools { maven 'maven3' }
    options {
        disableConcurrentBuilds()
        skipDefaultCheckout()
        timestamps()
        timeout(time: 90, unit: 'MINUTES')
    }
    parameters {
        string(name: 'SOURCE_BRANCH', defaultValue: 'feature/ci-quality-checks', description: 'Branch to build')
        choice(name: 'TARGET_PLATFORM', choices: ['linux/arm64', 'linux/amd64'], description: 'Platform for candidate image; match local Kubernetes node for a release')
        booleanParam(name: 'AZURE_ROUTING_DEMO', defaultValue: false, description: 'Lab only: switch and restore existing Azure service selectors, without deploying the candidate')
        booleanParam(name: 'LAB_ONLY', defaultValue: true, description: 'Test candidate locally; never publish or promote candidate')
    }
    environment {
        NAMESPACE = 'bp-demo'
        IMAGE_REPO = 'mgiridhar17/blood-pressure'
        CONTAINER_NAME = 'blood-pressure'
        SONAR_HOST_URL = 'http://sonarqube:9000'
        TRIVY_IMAGE = 'aquasec/trivy:0.77.0'
        K6_IMAGE = 'grafana/k6:latest'
        ZAP_IMAGE = 'ghcr.io/zaproxy/zaproxy:stable'
    }
    stages {
        stage('Checkout Code') {
            steps {
                deleteDir()
                git branch: params.SOURCE_BRANCH, url: 'https://github.com/giridhar280902-cloud/blood-pressure.git'
                script {
                    env.IMAGE_TAG = "ci-${env.BUILD_NUMBER}-${sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()}"
                }
                sh 'git log -1 --oneline; java -version; mvn -version; docker version; kubectl version --client'
            }
        }
        stage('Maven Build and Test') {
            steps { sh 'mvn --batch-mode clean verify' }
            post {
                always {
                    junit testResults: 'target/surefire-reports/*.xml', allowEmptyResults: true
                    archiveArtifacts artifacts: 'target/site/jacoco/**', allowEmptyArchive: true
                }
            }
        }
        stage('SonarQube Quality Gate') {
            steps {
                withCredentials([string(credentialsId: 'sonarqube-blood-pressure', variable: 'SONAR_TOKEN')]) {
                    sh '''
                        set +x
                        mvn --batch-mode org.sonarsource.scanner.maven:sonar-maven-plugin:5.9.0.7382:sonar \
                          -Dsonar.projectKey=blood-pressure \
                          -Dsonar.host.url="$SONAR_HOST_URL" \
                          -Dsonar.coverage.jacoco.xmlReportPaths=target/site/jacoco/jacoco.xml \
                          -Dsonar.qualitygate.wait=true
                    '''
                }
            }
        }
        stage('Dependency Scan') {
            steps {
                script {
                    env.DEP_SCAN = sh(script: 'sh ci/security-scan.sh dependency', returnStatus: true).toString()
                    if (!(env.DEP_SCAN in ['0', '42'])) { error('Dependency scanner execution failed') }
                    echo "Dependency gate exit code: ${env.DEP_SCAN}"
                }
            }
        }
        stage('Build Docker Image') {
            steps { sh 'docker build --pull --platform "$TARGET_PLATFORM" -t "$IMAGE_REPO:$IMAGE_TAG" .' }
        }
        stage('Container Scan') {
            steps {
                script {
                    env.IMAGE_SCAN = sh(script: 'sh ci/security-scan.sh image', returnStatus: true).toString()
                    if (!(env.IMAGE_SCAN in ['0', '42'])) { error('Image scanner execution failed') }
                    echo "Container gate exit code: ${env.IMAGE_SCAN}"
                }
            }
        }
        stage('Security Release Gate') {
            steps {
                script {
                    if (env.DEP_SCAN != '0' || env.IMAGE_SCAN != '0') {
                        if (!params.LAB_ONLY) { error('HIGH/CRITICAL findings: publishing and deployment blocked') }
                        unstable('Security gate failed; isolated lab testing only. No registry push or Kubernetes promotion.')
                    }
                }
            }
        }
        stage('Isolated Lab Tests') {
            when { expression { params.LAB_ONLY } }
            steps {
                script {
                    def rc = sh(script: 'sh ci/runtime-tests.sh lab', returnStatus: true)
                    if (rc == 20) { unstable('ZAP warning-only findings require review') }
                    else if (rc != 0) { error("Runtime test execution failed: ${rc}") }
                }
            }
        }
        stage('Azure Lab Routing Approval') {
            when { expression { params.LAB_ONLY && params.AZURE_ROUTING_DEMO } }
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    input message: 'Demonstrate routing and rollback of existing restricted Azure lab deployments? No candidate release.', ok: 'Approve Lab Demonstration'
                }
            }
        }
        stage('Azure Lab Routing and Rollback') {
            when { expression { params.LAB_ONLY && params.AZURE_ROUTING_DEMO } }
            steps {
                withCredentials([file(credentialsId: 'kubernetes-bp-azure-routing', variable: 'KUBECONFIG')]) {
                    sh 'sh ci/azure-routing-demo.sh'
                }
            }
        }
        stage('Push Docker Image') {
            when { expression { !params.LAB_ONLY } }
            steps {
                withCredentials([usernamePassword(credentialsId: 'dockerhub-blood-pressure', usernameVariable: 'DOCKERHUB_USER', passwordVariable: 'DOCKERHUB_TOKEN')]) {
                    sh '''
                        set +x
                        DOCKER_CONFIG=$(mktemp -d)
                        export DOCKER_CONFIG
                        trap 'rm -rf "$DOCKER_CONFIG"' EXIT
                        printf '%s' "$DOCKERHUB_TOKEN" | docker login --username "$DOCKERHUB_USER" --password-stdin
                        docker push "$IMAGE_REPO:$IMAGE_TAG"
                    '''
                }
            }
        }
        stage('Identify Active Environment') {
            when { expression { !params.LAB_ONLY } }
            steps {
                withCredentials([file(credentialsId: 'kubernetes-bp-demo', variable: 'KUBECONFIG')]) {
                    script {
                        env.ACTIVE = sh(script: 'kubectl get svc bp-live -n "$NAMESPACE" -o jsonpath=\'{.spec.selector.app}\'', returnStdout: true).trim()
                        if (env.ACTIVE == 'bp-blue') { env.INACTIVE = 'bp-green' }
                        else if (env.ACTIVE == 'bp-green') { env.INACTIVE = 'bp-blue' }
                        else { error("Unknown active environment: ${env.ACTIVE}") }
                        echo "Active: ${env.ACTIVE}; candidate: ${env.INACTIVE}"
                    }
                }
            }
        }
        stage('Deploy to Preview') {
            when { expression { !params.LAB_ONLY } }
            steps {
                withCredentials([file(credentialsId: 'kubernetes-bp-demo', variable: 'KUBECONFIG')]) {
                    sh '''
                        kubectl set image deployment/"$INACTIVE" "$CONTAINER_NAME=$IMAGE_REPO:$IMAGE_TAG" -n "$NAMESPACE"
                        kubectl rollout status deployment/"$INACTIVE" -n "$NAMESPACE" --timeout=180s
                        kubectl patch svc bp-preview -n "$NAMESPACE" -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$INACTIVE\\"}}}"
                    '''
                }
            }
        }
        stage('Preview E2E Performance and DAST') {
            when { expression { !params.LAB_ONLY } }
            steps {
                withCredentials([file(credentialsId: 'kubernetes-bp-demo', variable: 'KUBECONFIG')]) {
                    sh 'sh ci/runtime-tests.sh preview'
                }
            }
        }
        stage('Production Approval') {
            when { expression { !params.LAB_ONLY } }
            steps {
                timeout(time: 15, unit: 'MINUTES') {
                    input message: "Promote ${env.IMAGE_TAG} on ${env.INACTIVE} to production?", ok: 'Approve Deployment'
                }
            }
        }
        stage('Promote and Verify Production') {
            when { expression { !params.LAB_ONLY } }
            steps {
                withCredentials([file(credentialsId: 'kubernetes-bp-demo', variable: 'KUBECONFIG')]) {
                    script {
                        try {
                            sh '''
                                CURRENT=$(kubectl get svc bp-live -n "$NAMESPACE" -o jsonpath='{.spec.selector.app}')
                                test "$CURRENT" = "$ACTIVE"
                                kubectl patch svc bp-live -n "$NAMESPACE" -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$INACTIVE\\"}}}"
                                kubectl port-forward svc/bp-live 18081:80 -n "$NAMESPACE" > live-forward.log 2>&1 &
                                PF_PID=$!
                                trap 'kill "$PF_PID" 2>/dev/null || true' EXIT
                                curl --fail --silent --show-error --retry 10 --retry-delay 2 --retry-connrefused --max-time 10 http://127.0.0.1:18081/actuator/health
                                curl --fail --silent --show-error --max-time 10 http://127.0.0.1:18081/ -o /dev/null
                                kubectl patch svc bp-preview -n "$NAMESPACE" -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$ACTIVE\\"}}}"
                            '''
                        } catch (err) {
                            echo 'Promotion failed; checking rollback'
                            sh '''
                                CURRENT=$(kubectl get svc bp-live -n "$NAMESPACE" -o jsonpath='{.spec.selector.app}')
                                if [ "$CURRENT" = "$INACTIVE" ]; then
                                    kubectl patch svc bp-live -n "$NAMESPACE" -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$ACTIVE\\"}}}"
                                    kubectl patch svc bp-preview -n "$NAMESPACE" -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$INACTIVE\\"}}}"
                                    echo "Traffic restored to $ACTIVE"
                                fi
                            '''
                            error("Production promotion failed: ${err}")
                        }
                    }
                }
            }
        }
        stage('Deployment Summary') {
            when { expression { !params.LAB_ONLY } }
            steps {
                withCredentials([file(credentialsId: 'kubernetes-bp-demo', variable: 'KUBECONFIG')]) {
                    sh 'kubectl get deployments,pods,svc -n "$NAMESPACE" -o wide'
                    echo "Released ${env.IMAGE_TAG}; live=${env.INACTIVE}; previous=${env.ACTIVE}"
                }
            }
        }
    }
    post {
        always {
            archiveArtifacts artifacts: 'reports/**,e2e/playwright-report/**,preview-forward.log,live-forward.log', allowEmptyArchive: true
            junit testResults: 'reports/playwright/junit.xml', allowEmptyResults: true
        }
        success { echo 'Configured pipeline gates passed' }
        unstable { echo 'Lab results only; unresolved security findings; no candidate release' }
        failure { echo 'Pipeline failed; inspect reports and deployment state' }
        aborted { echo 'Pipeline aborted; verify the live selector before continuing' }
    }
}
