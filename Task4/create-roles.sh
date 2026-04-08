#!/bin/bash
# Скрипт создания ролей Kubernetes для PropDevelopment
# Создаёт Role/ClusterRole в соответствии с таблицей ролей

set -e

# === Создание namespace для доменов ===
echo "=== Создание namespace ==="
kubectl create namespace sales --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace tenant --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace finance --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace data --dry-run=client -o yaml | kubectl apply -f -

# === 1. Роль namespace-admin (Role в рамках namespace) ===
echo "=== Создание роли namespace-admin ==="
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: namespace-admin
  namespace: sales
rules:
  - apiGroups: ["", "apps", "batch", "networking.k8s.io"]
    resources:
      - pods
      - pods/log
      - pods/exec
      - deployments
      - replicasets
      - statefulsets
      - daemonsets
      - services
      - configmaps
      - secrets
      - jobs
      - cronjobs
      - ingresses
      - networkpolicies
      - serviceaccounts
      - persistentvolumeclaims
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: ["rbac.authorization.k8s.io"]
    resources:
      - roles
      - rolebindings
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
EOF

# Создаём аналогичные роли для других namespace
for NS in tenant finance data; do
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: namespace-admin
  namespace: ${NS}
rules:
  - apiGroups: ["", "apps", "batch", "networking.k8s.io"]
    resources:
      - pods
      - pods/log
      - pods/exec
      - deployments
      - replicasets
      - statefulsets
      - daemonsets
      - services
      - configmaps
      - secrets
      - jobs
      - cronjobs
      - ingresses
      - networkpolicies
      - serviceaccounts
      - persistentvolumeclaims
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: ["rbac.authorization.k8s.io"]
    resources:
      - roles
      - rolebindings
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
EOF
done

# === 2. Роль developer (Role в рамках namespace) ===
echo "=== Создание роли developer ==="
for NS in sales tenant finance data; do
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: developer
  namespace: ${NS}
rules:
  - apiGroups: ["", "apps", "batch"]
    resources:
      - pods
      - pods/log
      - pods/exec
      - deployments
      - replicasets
      - services
      - configmaps
      - jobs
      - persistentvolumeclaims
    verbs: ["get", "list", "watch", "create", "update", "patch", "delete"]
  - apiGroups: [""]
    resources:
      - events
    verbs: ["get", "list", "watch"]
EOF
done

# === 3. Роль viewer (Role в рамках namespace) ===
echo "=== Создание роли viewer ==="
for NS in sales tenant finance data; do
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: viewer
  namespace: ${NS}
rules:
  - apiGroups: ["", "apps", "batch", "networking.k8s.io"]
    resources:
      - pods
      - deployments
      - replicasets
      - statefulsets
      - daemonsets
      - services
      - configmaps
      - ingresses
      - events
      - jobs
      - cronjobs
      - persistentvolumeclaims
    verbs: ["get", "list", "watch"]
EOF
done

# === 4. Роль security-auditor (ClusterRole — доступ ко всем namespace) ===
echo "=== Создание роли security-auditor ==="
cat <<EOF | kubectl apply -f -
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: security-auditor
rules:
  - apiGroups: ["", "apps", "batch", "networking.k8s.io"]
    resources:
      - pods
      - deployments
      - replicasets
      - statefulsets
      - daemonsets
      - services
      - configmaps
      - secrets
      - ingresses
      - networkpolicies
      - serviceaccounts
      - events
      - persistentvolumes
      - persistentvolumeclaims
      - nodes
    verbs: ["get", "list", "watch"]
  - apiGroups: ["rbac.authorization.k8s.io"]
    resources:
      - roles
      - rolebindings
      - clusterroles
      - clusterrolebindings
    verbs: ["get", "list", "watch"]
  - apiGroups: ["policy"]
    resources:
      - podsecuritypolicies
    verbs: ["get", "list", "watch"]
EOF

echo "=== Все роли созданы ==="
echo ""
echo "Проверка созданных ролей:"
echo "--- Roles в namespace sales ---"
kubectl get roles -n sales
echo "--- ClusterRoles (custom) ---"
kubectl get clusterrole security-auditor
