
pipeline {
    agent any

    tools {
        maven 'maven3'
    }

    options {
        disableConcurrentBuilds()
        skipDefaultCheckout()
        timestamps()
    }

    environment {
        NAMESPACE = 'bp-demo'
        IMAGE_REPO = 'mgiridhar17/blood-pressure'
        CONTAINER_NAME = 'blood-pressure'
    }

    stages {

        stage('Welcome') {
            steps {
                echo 'Starting Blood Pressure CI/CD pipeline'
            }
        }

        stage('Checkout Code') {
            steps {
                git branch: 'main',
                    url: 'https://github.com/giridhar280902-cloud/blood-pressure.git'
            }
        }

        stage('Check Environment') {
            steps {
                sh '''
                    java --version
                    git --version
                    docker version
                    kubectl version --client
                '''
            }
        }

        stage('Inspection') {
            steps {
                sh '''
                    pwd
                    ls -ls
                '''
            }
        }

        stage('Maven Build and Test') {
            steps {
                sh 'mvn --batch-mode clean verify'
            }

            post {
                always {
                    junit testResults: 'target/surefire-reports/*.xml'
                }
                archiveArtifacts(
                    artifacts: 'target/site/jacoco/**/*',
                    allowEmptyArchive: true
                )
            }
        }

        stage('Build Docker Image') {
            steps {
                sh '''
                    docker build -f Dockerfile \
                    -t "$IMAGE_REPO:$BUILD_NUMBER" .
                '''
            }
        }

        stage('Push Docker Image') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'dockerhub-blood-pressure',
                        usernameVariable: 'DOCKERHUB_USER',
                        passwordVariable: 'DOCKERHUB_TOKEN'
                    )
                ]) {
                    sh '''
                        set +x

                        DOCKER_CONFIG="$(mktemp -d)"
                        export DOCKER_CONFIG

                        trap 'rm -rf "$DOCKER_CONFIG"' EXIT

                        printf '%s' "$DOCKERHUB_TOKEN" |
                        docker login \
                        --username "$DOCKERHUB_USER" \
                        --password-stdin

                        docker push "$IMAGE_REPO:$BUILD_NUMBER"
                    '''
                }
            }
        }

        stage('Identify Active Environment') {
            steps {
                withCredentials([
                    file(
                        credentialsId: 'kubernetes-bp-demo',
                        variable: 'KUBECONFIG'
                    )
                ]) {
                    script {
                        env.ACTIVE = sh(
                            script: '''
                                kubectl get svc bp-live \
                                -n "$NAMESPACE" \
                                -o jsonpath='{.spec.selector.app}'
                            ''',
                            returnStdout: true
                        ).trim()

                        if (env.ACTIVE == 'bp-blue') {
                            env.INACTIVE = 'bp-green'
                        } else if (env.ACTIVE == 'bp-green') {
                            env.INACTIVE = 'bp-blue'
                        } else {
                            error("Unknown live environment: ${env.ACTIVE}")
                        }

                        echo "Active environment: ${env.ACTIVE}"
                        echo "Target environment: ${env.INACTIVE}"
                    }
                }
            }
        }

        stage('Deploy to Preview') {
            steps {
                withCredentials([
                    file(
                        credentialsId: 'kubernetes-bp-demo',
                        variable: 'KUBECONFIG'
                    )
                ]) {
                    sh '''
                        kubectl set image deployment/"$INACTIVE" \
                        "$CONTAINER_NAME=$IMAGE_REPO:$BUILD_NUMBER" \
                        -n "$NAMESPACE"

                        kubectl rollout status deployment/"$INACTIVE" \
                        -n "$NAMESPACE" \
                        --timeout=180s

                        kubectl patch svc bp-preview \
                        -n "$NAMESPACE" \
                        -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$INACTIVE\\"}}}"
                    '''
                }
            }
        }

        stage('Preview Smoke Test') {
            steps {
                withCredentials([
                    file(
                        credentialsId: 'kubernetes-bp-demo',
                        variable: 'KUBECONFIG'
                    )
                ]) {
                    sh '''
                        kubectl port-forward svc/bp-preview \
                        18083:80 -n "$NAMESPACE" \
                        > preview-forward.log 2>&1 &

                        PF_PID=$!
                        trap 'kill "$PF_PID" 2>/dev/null || true' EXIT

                        curl --fail --silent --show-error \
                        --retry 10 \
                        --retry-delay 2 \
                        --retry-connrefused \
                        --max-time 10 \
                        http://127.0.0.1:18083/

                        echo "Preview smoke test passed"
                    '''
                }
            }
        }

        stage('Production Approval') {
            steps {
                timeout(time: 15, unit: 'MINUTES') {
                    input message: "Promote build ${BUILD_NUMBER} on ${INACTIVE} to production?",
                          ok: 'Approve Deployment'
                }
            }
        }

        stage('Promote and Verify Production') {
            steps {
                withCredentials([
                    file(
                        credentialsId: 'kubernetes-bp-demo',
                        variable: 'KUBECONFIG'
                    )
                ]) {
                    script {
                        try {
                            sh '''
                                CURRENT=$(kubectl get svc bp-live \
                                -n "$NAMESPACE" \
                                -o jsonpath='{.spec.selector.app}')

                                test "$CURRENT" = "$ACTIVE"

                                kubectl patch svc bp-live \
                                -n "$NAMESPACE" \
                                -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$INACTIVE\\"}}}"

                                kubectl port-forward svc/bp-live \
                                18081:80 -n "$NAMESPACE" \
                                > live-forward.log 2>&1 &

                                PF_PID=$!
                                trap 'kill "$PF_PID" 2>/dev/null || true' EXIT

                                curl --fail --silent --show-error \
                                --retry 10 \
                                --retry-delay 2 \
                                --retry-connrefused \
                                --max-time 10 \
                                http://127.0.0.1:18081/

                                echo "Production smoke test passed"

                                kubectl patch svc bp-preview \
                                -n "$NAMESPACE" \
                                -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$ACTIVE\\"}}}"
                            '''
                        } catch (err) {
                            echo 'Promotion failed. Checking whether rollback is required.'

                            sh '''
                                CURRENT=$(kubectl get svc bp-live \
                                -n "$NAMESPACE" \
                                -o jsonpath='{.spec.selector.app}')

                                if [ "$CURRENT" = "$INACTIVE" ]; then
                                    kubectl patch svc bp-live \
                                    -n "$NAMESPACE" \
                                    -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$ACTIVE\\"}}}"

                                    kubectl patch svc bp-preview \
                                    -n "$NAMESPACE" \
                                    -p "{\\"spec\\":{\\"selector\\":{\\"app\\":\\"$INACTIVE\\"}}}"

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
            steps {
                withCredentials([
                    file(
                        credentialsId: 'kubernetes-bp-demo',
                        variable: 'KUBECONFIG'
                    )
                ]) {
                    sh '''
                        kubectl get deployments -n "$NAMESPACE"
                        kubectl get pods -n "$NAMESPACE"
                        kubectl get svc -n "$NAMESPACE" -o wide
                    '''

                    echo "Production environment: ${INACTIVE}"
                    echo "Previous environment: ${ACTIVE}"
                    echo "Released build: ${BUILD_NUMBER}"
                }
            }
        }
    }

    post {
        success {
            echo 'CI/CD pipeline completed successfully'
        }

        failure {
            echo 'Pipeline failed. Review console output and deployment status.'
        }

        aborted {
            echo 'Pipeline aborted. Check the live service before continuing.'
        }
    }
}
