#!/bin/bash
# Скрипт создания пользователей Kubernetes для PropDevelopment
# Пользователи создаются через генерацию сертификатов и CSR

set -e

USERS_DIR="./users-certs"
mkdir -p "$USERS_DIR"

# Функция для создания пользователя через CertificateSigningRequest
create_user() {
    local USERNAME=$1
    local GROUP=$2

    echo "=== Создание пользователя: $USERNAME (группа: $GROUP) ==="

    # 1. Генерация приватного ключа
    openssl genrsa -out "${USERS_DIR}/${USERNAME}.key" 2048

    # 2. Создание CSR (Certificate Signing Request)
    # O= задаёт группу пользователя, CN= задаёт имя пользователя
    openssl req -new \
        -key "${USERS_DIR}/${USERNAME}.key" \
        -out "${USERS_DIR}/${USERNAME}.csr" \
        -subj "/CN=${USERNAME}/O=${GROUP}"

    # 3. Кодирование CSR в base64
    CSR_BASE64=$(cat "${USERS_DIR}/${USERNAME}.csr" | base64 | tr -d '\n')

    # 4. Создание CertificateSigningRequest в Kubernetes
    cat <<EOF | kubectl apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: ${USERNAME}-csr
spec:
  request: ${CSR_BASE64}
  signerName: kubernetes.io/kube-apiserver-client
  usages:
    - client auth
EOF

    # 5. Одобрение CSR
    kubectl certificate approve "${USERNAME}-csr"

    # 6. Получение подписанного сертификата
    kubectl get csr "${USERNAME}-csr" -o jsonpath='{.status.certificate}' | base64 -d > "${USERS_DIR}/${USERNAME}.crt"

    # 7. Настройка kubeconfig для пользователя
    kubectl config set-credentials "${USERNAME}" \
        --client-certificate="${USERS_DIR}/${USERNAME}.crt" \
        --client-key="${USERS_DIR}/${USERNAME}.key"

    echo "Пользователь $USERNAME создан успешно."
    echo ""
}

# === Создание пользователей ===

# DevOps-инженер домена продаж (namespace-admin)
create_user "devops-sales" "namespace-admins"

# Разработчик домена продаж (developer)
create_user "dev-sales" "developers"

# Специалист по ИБ (security-auditor)
create_user "security-officer" "security-auditors"

# Бизнес-аналитик (viewer)
create_user "analyst-sales" "viewers"

echo "=== Все пользователи созданы ==="
kubectl config view --minify
